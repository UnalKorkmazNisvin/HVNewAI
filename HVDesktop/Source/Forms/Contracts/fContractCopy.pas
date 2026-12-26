unit fContractCopy;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.CheckLst,
  Vcl.ComCtrls,
  fContracts;

type
  /// Seçili kontrattan yeni bir taslak kontrat açar (Sql\115 CrudContractCopies). Alanlar kaynağın değerleriyle gelir;
  /// sezon ve tarihler sunucunun önerisidir (kaynağın bir yıl sonraki sezonu) ve sezon değişince yeniden okunur.
  /// Kontrat girişi eski sistemdeyken ('ContractEntryOpen' = 0) pencere açılır, kayıt kapalıdır.
  TfrmContractCopy = class(TForm)
    lblSource: TLabel;
    lblRevision: TLabel;
    cmbRevision: TComboBox;
    lblSeason: TLabel;
    cmbSeason: TComboBox;
    lblOperator: TLabel;
    cmbOperator: TComboBox;
    lblUsage: TLabel;
    cmbUsage: TComboBox;
    lblBoard: TLabel;
    cmbBoard: TComboBox;
    lblCurrency: TLabel;
    cmbCurrency: TComboBox;
    lblMarket: TLabel;
    cmbMarket: TComboBox;
    lblSigned: TLabel;
    dtpSigned: TDateTimePicker;
    lblPriceRate: TLabel;
    edtPriceRate: TEdit;
    lblDateFrom: TLabel;
    dtpDateFrom: TDateTimePicker;
    lblDateTo: TLabel;
    dtpDateTo: TDateTimePicker;
    lblSalesFrom: TLabel;
    dtpSalesFrom: TDateTimePicker;
    lblSalesTo: TLabel;
    dtpSalesTo: TDateTimePicker;
    chkPrices: TCheckBox;
    chkAllotments: TCheckBox;
    chkActions: TCheckBox;
    lblNotes: TLabel;
    edtNotes: TEdit;
    lblInfo: TLabel;
    lblCountries: TLabel;
    clbCountries: TCheckListBox;
    btnSave: TButton;
    btnCancel: TButton;
    procedure btnSaveClick(Sender: TObject);
    procedure chkPricesClick(Sender: TObject);
    procedure cmbSeasonChange(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  strict private
    FBusy: Boolean;
    /// Sunucunun önerisi okundu; okunmadan kayıt açılmaz.
    FLoaded: Boolean;
    FEntryOpen: Boolean;
    FCanCopyActions: Boolean;
    FContractID: Integer;
    /// Kaynağın pazarı ve ülkeleri: değişmediyse gönderilmez, sunucu kaynağınkileri kopyalar.
    FMarketID: Integer;
    FCountryIDs: string;
    FResultID: Integer;
    function CheckedCountries: string;
    function DataJson(APriceRate: Double): string;
    procedure FillBox(ABox: TComboBox; const AChoices: TArray<TContractChoice>; const AKind: string;
      ASelectID: Integer);
    procedure FillCountries(const AChoices: TArray<TContractChoice>; const ACountryIDs: string);
    procedure ProposalLoaded(const AJson: string; const AError: string);
    procedure SaveFinished(AID: Integer; const AError: string);
    procedure SelectBox(ABox: TComboBox; AID: Integer);
    procedure Setup(ASource: TJSONObject; const AChoices: TArray<TContractChoice>; ARevisionID: Integer);
    procedure ShowProposal(ARow: TJSONObject);
    procedure StartProposal(ASeasonID: Integer);
    procedure StartSave(const ADataJson: string);
    function TryPriceRate(out ARate: Double): Boolean;
    procedure UpdateState;
  public
    /// ASource: kontratın GetContractsItem kaydı. AChoices: kontrat ekranının seçim listeleri; kaynağın revizyonları
    /// C_KIND_REVISION türüyle eklenmiş olmalıdır. ARevisionID: fiyatı önerilen revizyon (ilk fiyat). Açılan kontratın
    /// numarasını döndürür; vazgeçilirse 0.
    class function Execute(ASource: TJSONObject; const AChoices: TArray<TContractChoice>;
      ARevisionID: Integer): Integer; static;
  end;

implementation

{$R *.dfm}

uses
  System.DateUtils,
  System.Generics.Collections,
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  uUserGrants;

const
  C_CAP_LOADING     = 23713;   // Loading...
  C_ENTITY_COPIES   = 'contractcopies';
  C_FORM_ACTIONS    = 10244;   // Actions: aksiyonları kopyalamak da onun Create yetkisini ister
  C_FIELD_ITEMS     = 'items';
  C_KIND_COUNTRY    = 'Country';
  C_FLAG_ON         = 1;
  C_NO_ID           = 0;
  C_DATE_LENGTH     = 10;
  C_FORMAT_JSON     = 'yyyy-mm-dd';
  C_PRICE_RATE_MIN  = -99;     // sunucudaki sınırlar (Sql\115)
  C_PRICE_RATE_MAX  = 900;

// Seçilen satırın numarası; satırın nesnesinde durur (FillBox).
function BoxID(ABox: TComboBox): Integer;
begin
  Result := C_NO_ID;
  if ABox.ItemIndex >= 0 then
    Result := Integer(NativeInt(ABox.Items.Objects[ABox.ItemIndex]));
end;

function FlagOf(ABox: TCheckBox): TJSONNumber;
begin
  Result := TJSONNumber.Create(Ord(ABox.Checked));
end;

function IsoDate(APicker: TDateTimePicker): string;
begin
  Result := FormatDateTime(C_FORMAT_JSON, APicker.Date);
end;

procedure ShowDate(APicker: TDateTimePicker; ARow: TJSONObject; const AField: string);
var
  LDate: TDateTime;
begin
  if TryISO8601ToDate(Copy(TJsonHelper.Str(ARow, AField), 1, C_DATE_LENGTH), LDate) then
    APicker.Date := LDate;
end;

{ TfrmContractCopy }

class function TfrmContractCopy.Execute(ASource: TJSONObject; const AChoices: TArray<TContractChoice>;
  ARevisionID: Integer): Integer;
var
  LForm: TfrmContractCopy;
begin
  LForm := TfrmContractCopy.Create(Application);
  try
    LForm.Setup(ASource, AChoices, ARevisionID);
    if LForm.ShowModal = mrOk then
      Result := LForm.FResultID
    else
      Result := C_NO_ID;
  finally
    LForm.Free;
  end;
end;

procedure TfrmContractCopy.Setup(ASource: TJSONObject; const AChoices: TArray<TContractChoice>;
  ARevisionID: Integer);
begin
  FContractID     := TJsonHelper.Int(ASource, 'ContractID');
  FMarketID       := TJsonHelper.Int(ASource, 'MarketID');
  FCanCopyActions := TUserGrants.Can(C_FORM_ACTIONS, gaCreate);
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  Caption               := TLocalizer.Text('Contracts.Copy', 'Copy Contract');
  lblPriceRate.Caption  := TLocalizer.Text('Contracts.PriceChange', 'Price Change (%)');
  chkPrices.Caption     := TLocalizer.Text('Contracts.CopyPrices', 'Copy Prices');
  chkAllotments.Caption := TLocalizer.Text('Contracts.CopyAllotments', 'Copy Allotments');
  chkActions.Caption    := TLocalizer.Text('Contracts.CopyActions', 'Copy Actions');
  chkActions.Checked    := FCanCopyActions;
  lblInfo.Font.Color    := C_NAV_COLOR_SUBTLE;
  lblSource.Caption     := Format('%d | %s | %s', [FContractID, TJsonHelper.Str(ASource, 'HotelName'),
    TJsonHelper.Str(ASource, 'OperatorName')]);
  FillBox(cmbRevision, AChoices, C_KIND_REVISION, ARevisionID);
  FillBox(cmbSeason, AChoices, 'Season', TJsonHelper.Int(ASource, 'SeasonID'));
  FillBox(cmbOperator, AChoices, 'Operator', TJsonHelper.Int(ASource, 'OperatorID'));
  FillBox(cmbUsage, AChoices, 'Usage', TJsonHelper.Int(ASource, 'UsageID'));
  FillBox(cmbBoard, AChoices, 'Board', TJsonHelper.Int(ASource, 'BoardID'));
  FillBox(cmbCurrency, AChoices, 'Currency', TJsonHelper.Int(ASource, 'CurrencyID'));
  FillBox(cmbMarket, AChoices, 'Market', FMarketID);
  FillCountries(AChoices, TJsonHelper.Str(ASource, 'CountryIDs'));
  FCountryIDs := CheckedCountries;
  StartProposal(C_NO_ID);
end;

procedure TfrmContractCopy.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

procedure TfrmContractCopy.FillBox(ABox: TComboBox; const AChoices: TArray<TContractChoice>; const AKind: string;
  ASelectID: Integer);
var
  LChoice: TContractChoice;
begin
  ABox.Items.BeginUpdate;
  try
    ABox.Items.Clear;
    for LChoice in AChoices do
    begin
      if LChoice.Kind = AKind then
        ABox.Items.AddObject(LChoice.Name, TObject(NativeInt(LChoice.ID)));
    end;
  finally
    ABox.Items.EndUpdate;
  end;
  SelectBox(ABox, ASelectID);
end;

// Listede olmayan (ör. pasif) kayıt numarasıyla eklenir: kaynağın değeri sessizce değişmesin.
procedure TfrmContractCopy.SelectBox(ABox: TComboBox; AID: Integer);
var
  LIndex: Integer;
begin
  LIndex := ABox.Items.IndexOfObject(TObject(NativeInt(AID)));
  if (LIndex < 0) and (AID <> C_NO_ID) then
    LIndex := ABox.Items.AddObject('#' + IntToStr(AID), TObject(NativeInt(AID)));
  ABox.ItemIndex := LIndex;
end;

// Kaynağın ülkeleri işaretli ve en üsttedir.
procedure TfrmContractCopy.FillCountries(const AChoices: TArray<TContractChoice>; const ACountryIDs: string);
var
  LChoice: TContractChoice;
  LCount: Integer;
  LList: string;
begin
  LCount := 0;
  LList  := ',' + ACountryIDs.Replace(' ', '') + ',';
  clbCountries.Items.BeginUpdate;
  try
    clbCountries.Items.Clear;
    for LChoice in AChoices do
    begin
      if LChoice.Kind = C_KIND_COUNTRY then
      begin
        if LList.Contains(',' + IntToStr(LChoice.ID) + ',') then
        begin
          clbCountries.Items.InsertObject(LCount, LChoice.Name, TObject(NativeInt(LChoice.ID)));
          clbCountries.Checked[LCount] := True;
          Inc(LCount);
        end
        else
          clbCountries.Items.AddObject(LChoice.Name, TObject(NativeInt(LChoice.ID)));
      end;
    end;
  finally
    clbCountries.Items.EndUpdate;
  end;
end;

function TfrmContractCopy.CheckedCountries: string;
var
  LIDs: TStringList;
  LIndex: Integer;
begin
  LIDs := TStringList.Create;
  try
    for LIndex := 0 to clbCountries.Items.Count - 1 do
    begin
      if clbCountries.Checked[LIndex] then
        LIDs.Add(IntToStr(NativeInt(clbCountries.Items.Objects[LIndex])));
    end;
    Result := string.Join(',', LIDs.ToStringArray);
  finally
    LIDs.Free;
  end;
end;

procedure TfrmContractCopy.UpdateState;
begin
  btnSave.Enabled      := FLoaded and FEntryOpen and not FBusy;
  btnCancel.Enabled    := not FBusy;
  cmbSeason.Enabled    := not FBusy;
  chkActions.Enabled   := FCanCopyActions;
  edtPriceRate.Enabled := chkPrices.Checked;
end;

procedure TfrmContractCopy.chkPricesClick(Sender: TObject);
begin
  UpdateState;
end;

procedure TfrmContractCopy.cmbSeasonChange(Sender: TObject);
begin
  if not FBusy and (BoxID(cmbSeason) <> C_NO_ID) then
    StartProposal(BoxID(cmbSeason));
end;

{ Öneri }

procedure TfrmContractCopy.StartProposal(ASeasonID: Integer);
var
  LClient: THVApiClient;
  LFilterJson: string;
  LSelf: TfrmContractCopy;
begin
  LFilterJson := Format('{"Language":"%s","ContractID":%d,"SeasonID":%d}',
    [TLocalizer.Language, FContractID, ASeasonID]);
  LClient := TAppContext.Client;
  LSelf   := Self;
  FBusy   := True;
  FLoaded := False;
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  UpdateState;
  TTask.Run(
    procedure
    var
      LError: string;
      LResult: string;
    begin
      LError  := '';
      LResult := '';
      try
        LResult := LClient.EntityList(C_ENTITY_COPIES, LFilterJson);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.ProposalLoaded(LResult, LError);
        end);
    end);
end;

procedure TfrmContractCopy.ProposalLoaded(const AJson: string; const AError: string);
var
  LItems: TJSONValue;
  LRoot: TJSONValue;
begin
  FBusy           := False;
  lblInfo.Caption := AError;
  if AError = '' then
  begin
    LRoot := TJSONObject.ParseJSONValue(AJson);
    try
      LItems := nil;
      if LRoot is TJSONObject then
        LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
      if (LItems is TJSONArray) and (TJSONArray(LItems).Count > 0) and
        (TJSONArray(LItems).Items[0] is TJSONObject) then
        ShowProposal(TJSONObject(TJSONArray(LItems).Items[0]));
    finally
      LRoot.Free;
    end;
  end;
  UpdateState;
end;

procedure TfrmContractCopy.ShowProposal(ARow: TJSONObject);
begin
  FLoaded    := True;
  FEntryOpen := TJsonHelper.Int(ARow, 'EntryOpen') = C_FLAG_ON;
  SelectBox(cmbSeason, TJsonHelper.Int(ARow, 'SeasonID'));
  ShowDate(dtpDateFrom, ARow, 'DateFrom');
  ShowDate(dtpDateTo, ARow, 'DateTo');
  ShowDate(dtpSalesFrom, ARow, 'SalesFrom');
  ShowDate(dtpSalesTo, ARow, 'SalesTo');
  chkActions.Caption := Format('%s (%d)', [TLocalizer.Text('Contracts.CopyActions', 'Copy Actions'),
    TJsonHelper.Int(ARow, 'ActionCount')]);
  if not FEntryOpen then
    lblInfo.Caption := TLocalizer.Text('Contracts.CopyClosed',
      'Contracts are still entered in the old system. The copy cannot be saved yet.');
end;

{ Kayıt }

// Ondalık ayırıcı nokta ya da virgül olabilir; boş bırakılan alan 0'dır.
function TfrmContractCopy.TryPriceRate(out ARate: Double): Boolean;
var
  LText: string;
begin
  ARate  := 0;
  LText  := Trim(edtPriceRate.Text).Replace(',', '.');
  Result := not chkPrices.Checked or (LText = '') or (TryStrToFloat(LText, ARate, TFormatSettings.Invariant) and
    (ARate >= C_PRICE_RATE_MIN) and (ARate <= C_PRICE_RATE_MAX));
end;

function TfrmContractCopy.DataJson(APriceRate: Double): string;
var
  LCountryIDs: string;
  LJson: TJSONObject;
begin
  LCountryIDs := CheckedCountries;
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('SourceContractID', TJSONNumber.Create(FContractID));
    LJson.AddPair('SourceRevisionID', TJSONNumber.Create(BoxID(cmbRevision)));
    LJson.AddPair('OperatorID', TJSONNumber.Create(BoxID(cmbOperator)));
    LJson.AddPair('SeasonID', TJSONNumber.Create(BoxID(cmbSeason)));
    LJson.AddPair('BoardID', TJSONNumber.Create(BoxID(cmbBoard)));
    LJson.AddPair('CurrencyID', TJSONNumber.Create(BoxID(cmbCurrency)));
    LJson.AddPair('UsageID', TJSONNumber.Create(BoxID(cmbUsage)));
    LJson.AddPair('MarketID', TJSONNumber.Create(BoxID(cmbMarket)));
    if (BoxID(cmbMarket) <> FMarketID) or (LCountryIDs <> FCountryIDs) then
      LJson.AddPair('CountryIDs', LCountryIDs);
    LJson.AddPair('DateFrom', IsoDate(dtpDateFrom));
    LJson.AddPair('DateTo', IsoDate(dtpDateTo));
    LJson.AddPair('SalesFrom', IsoDate(dtpSalesFrom));
    LJson.AddPair('SalesTo', IsoDate(dtpSalesTo));
    if dtpSigned.Checked then
      LJson.AddPair('Signed', IsoDate(dtpSigned));
    LJson.AddPair('Notes', Trim(edtNotes.Text));
    LJson.AddPair('PriceRate', TJSONNumber.Create(APriceRate));
    LJson.AddPair('CopyPrices', FlagOf(chkPrices));
    LJson.AddPair('CopyAllotments', FlagOf(chkAllotments));
    LJson.AddPair('CopyActions', FlagOf(chkActions));
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

procedure TfrmContractCopy.btnSaveClick(Sender: TObject);
var
  LRate: Double;
begin
  if FBusy or not FLoaded or not FEntryOpen then
    Exit;
  if TryPriceRate(LRate) then
    StartSave(DataJson(LRate))
  else
  begin
    lblInfo.Caption := TLocalizer.Text('Contracts.PriceChangeInvalid',
      'The price change must be a number between -99 and 900.');
    edtPriceRate.SetFocus;
  end;
end;

procedure TfrmContractCopy.StartSave(const ADataJson: string);
var
  LClient: THVApiClient;
  LDataJson: string;
  LSelf: TfrmContractCopy;
begin
  LClient   := TAppContext.Client;
  LDataJson := ADataJson;
  LSelf     := Self;
  FBusy     := True;
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  UpdateState;
  TTask.Run(
    procedure
    var
      LError: string;
      LID: Integer;
    begin
      LError := '';
      LID    := C_NO_ID;
      try
        LID := LClient.EntitySave(C_ENTITY_COPIES, C_NO_ID, LDataJson);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.SaveFinished(LID, LError);
        end);
    end);
end;

procedure TfrmContractCopy.SaveFinished(AID: Integer; const AError: string);
begin
  FBusy           := False;
  lblInfo.Caption := AError;
  UpdateState;
  if AError = '' then
  begin
    FResultID   := AID;
    ModalResult := mrOk;
  end;
end;

end.
