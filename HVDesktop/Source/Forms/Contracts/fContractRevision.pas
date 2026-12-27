unit fContractRevision;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  fContracts;

type
  /// Seçili kontrata yeni bir fiyat revizyonu açar (Sql\093 CrudContractRevisions, CREATE). Dönemler, odalar ve
  /// fiyatlar seçilen revizyondan kopyalanır, fiyatlar yüzdeyle değişebilir. Revizyon taslaktır. Tarihler bugünden ilk
  /// fiyatın sonuna kadar önerilir. Kontrat girişi eski sistemdeyken ('ContractEntryOpen' = 0) kayıt kapalıdır.
  TfrmContractRevision = class(TForm)
    lblSource: TLabel;
    lblRevision: TLabel;
    cmbRevision: TComboBox;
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
    lblNotes: TLabel;
    edtNotes: TEdit;
    lblInfo: TLabel;
    btnSave: TButton;
    btnCancel: TButton;
    procedure btnSaveClick(Sender: TObject);
    procedure dtpSalesChange(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  strict private
    FBusy: Boolean;
    FEntryOpen: Boolean;
    FContractID: Integer;
    FResultID: Integer;
    /// Kontratın revizyonları; sahibi kontrat ekranıdır.
    FRevisions: TContractItems;
    function DataJson(APriceRate: Double): string;
    function OverlapText: string;
    procedure ProposeDates;
    procedure SaveFinished(AID: Integer; const AError: string);
    procedure Setup(ASource: TJSONObject; ARevisions: TContractItems; const AChoices: TArray<TContractChoice>;
      ARevisionID: Integer);
    procedure ShowState;
    procedure StartSave(const ADataJson: string);
    function TryPriceRate(out ARate: Double): Boolean;
    procedure UpdateState;
  public
    /// ASource: kontratın GetContractsItem kaydı. ARevisions: kontratın revizyonları (GetContractRevisionsList);
    /// AChoices aynı satırların C_KIND_REVISION türündeki seçim listesidir. ARevisionID: kaynak olarak önerilen
    /// revizyon. Açılan revizyonun numarasını döndürür; vazgeçilirse 0.
    class function Execute(ASource: TJSONObject; ARevisions: TContractItems; const AChoices: TArray<TContractChoice>;
      ARevisionID: Integer): Integer; static;
  end;

implementation

{$R *.dfm}

uses
  System.DateUtils,
  System.Generics.Collections,
  System.Math,
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uJsonHelper,
  uLocalizer,
  uNavPane;

const
  C_CAP_LOADING      = 23713;   // Loading...
  C_ENTITY_REVISIONS = 'contractrevisions';
  C_FIELD_SALES_FROM = 'SalesFrom';
  C_FIELD_SALES_TO   = 'SalesTo';
  C_FLAG_ON          = 1;
  C_NO_ID            = 0;
  C_STATUS_PUBLISHED = 1;
  C_DATE_LENGTH      = 10;
  C_FORMAT_JSON      = 'yyyy-mm-dd';
  C_PRICE_RATE_MIN   = -99;     // sunucudaki sınırlar (Sql\093)
  C_PRICE_RATE_MAX   = 900;

function IsoDate(APicker: TDateTimePicker): string;
begin
  Result := FormatDateTime(C_FORMAT_JSON, APicker.Date);
end;

// Okunamayan tarih bugündür.
function DateOf(ARow: TJSONObject; const AField: string): TDateTime;
begin
  if not TryISO8601ToDate(Copy(TJsonHelper.Str(ARow, AField), 1, C_DATE_LENGTH), Result) then
    Result := Date;
end;

// İlk fiyat dışında, satışta olan revizyon: satış tarihleri birbiriyle çakışamayanlar.
function IsPublishedRevision(ARow: TJSONObject): Boolean;
begin
  Result := (TJsonHelper.Int(ARow, 'RevisionNo') > 0) and (TJsonHelper.Int(ARow, 'Status') = C_STATUS_PUBLISHED);
end;

{ TfrmContractRevision }

class function TfrmContractRevision.Execute(ASource: TJSONObject; ARevisions: TContractItems;
  const AChoices: TArray<TContractChoice>; ARevisionID: Integer): Integer;
var
  LForm: TfrmContractRevision;
begin
  LForm := TfrmContractRevision.Create(Application);
  try
    LForm.Setup(ASource, ARevisions, AChoices, ARevisionID);
    if LForm.ShowModal = mrOk then
      Result := LForm.FResultID
    else
      Result := C_NO_ID;
  finally
    LForm.Free;
  end;
end;

procedure TfrmContractRevision.Setup(ASource: TJSONObject; ARevisions: TContractItems;
  const AChoices: TArray<TContractChoice>; ARevisionID: Integer);
var
  LChoice: TContractChoice;
begin
  FContractID := TJsonHelper.Int(ASource, 'ContractID');
  FEntryOpen  := TJsonHelper.Int(ASource, 'EntryOpen') = C_FLAG_ON;
  FRevisions  := ARevisions;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  Caption              := TLocalizer.Text('Contracts.NewRevision', 'New Revision');
  lblRevision.Caption  := TLocalizer.Text('Contracts.SourceRevision', 'Source Revision');
  lblPriceRate.Caption := TLocalizer.Text('Contracts.PriceChange', 'Price Change (%)');
  lblInfo.Font.Color   := C_NAV_COLOR_SUBTLE;
  lblSource.Caption    := Format('%d | %s | %s', [FContractID, TJsonHelper.Str(ASource, 'HotelName'),
    TJsonHelper.Str(ASource, 'OperatorName')]);
  for LChoice in AChoices do
    cmbRevision.Items.AddObject(LChoice.Name, TObject(NativeInt(LChoice.ID)));
  cmbRevision.ItemIndex := Max(0, cmbRevision.Items.IndexOfObject(TObject(NativeInt(ARevisionID))));
  ProposeDates;
  ShowState;
end;

procedure TfrmContractRevision.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

// Satış bugün, bitmiş bir revizyon varsa en erken onun ertesi günü başlar ve ilk fiyatla biter. Konaklama satıştan önce
// başlayamaz (sunucu 21507).
procedure TfrmContractRevision.ProposeDates;
var
  LFirst: TJSONObject;
  LItem: TJSONObject;
  LSalesFrom: TDateTime;
  LSalesTo: TDateTime;
begin
  LFirst := nil;
  for LItem in FRevisions do
  begin
    if TJsonHelper.Int(LItem, 'RevisionNo') = 0 then
      LFirst := LItem;
  end;
  if LFirst = nil then
    Exit;
  LSalesTo   := DateOf(LFirst, C_FIELD_SALES_TO);
  LSalesFrom := Max(Date, DateOf(LFirst, C_FIELD_SALES_FROM));
  for LItem in FRevisions do
  begin
    if IsPublishedRevision(LItem) and (DateOf(LItem, C_FIELD_SALES_TO) < LSalesTo) then
      LSalesFrom := Max(LSalesFrom, IncDay(DateOf(LItem, C_FIELD_SALES_TO)));
  end;
  if LSalesFrom > LSalesTo then
    LSalesFrom := DateOf(LFirst, C_FIELD_SALES_FROM);
  dtpSalesFrom.Date := LSalesFrom;
  dtpSalesTo.Date   := LSalesTo;
  dtpDateFrom.Date  := Max(DateOf(LFirst, 'DateFrom'), LSalesFrom);
  dtpDateTo.Date    := DateOf(LFirst, 'DateTo');
end;

// Satış tarihleri kesişen, satıştaki revizyonun uyarısı; yoksa boş. Taslak yine de kaydedilir.
function TfrmContractRevision.OverlapText: string;
var
  LItem: TJSONObject;
begin
  Result := '';
  for LItem in FRevisions do
  begin
    if IsPublishedRevision(LItem) and (TJsonHelper.Str(LItem, C_FIELD_SALES_FROM) <= IsoDate(dtpSalesTo)) and
      (TJsonHelper.Str(LItem, C_FIELD_SALES_TO) >= IsoDate(dtpSalesFrom)) then
      Result := Format(TLocalizer.Text('Contracts.RevisionOverlap',
        'Revision %d is on sale in these sales dates. The new revision cannot be published while they overlap.'),
        [TJsonHelper.Int(LItem, 'RevisionNo')]);
  end;
end;

procedure TfrmContractRevision.ShowState;
begin
  if FEntryOpen then
    lblInfo.Caption := OverlapText
  else
    lblInfo.Caption := TLocalizer.Text('Contracts.RevisionClosed',
      'Contracts are still entered in the old system. The revision cannot be saved yet.');
  UpdateState;
end;

procedure TfrmContractRevision.UpdateState;
begin
  btnSave.Enabled   := FEntryOpen and not FBusy;
  btnCancel.Enabled := not FBusy;
end;

procedure TfrmContractRevision.dtpSalesChange(Sender: TObject);
begin
  if not FBusy then
    ShowState;
end;

{ Kayıt }

// Ondalık ayırıcı nokta ya da virgül olabilir; boş bırakılan alan 0'dır.
function TfrmContractRevision.TryPriceRate(out ARate: Double): Boolean;
var
  LText: string;
begin
  ARate  := 0;
  LText  := Trim(edtPriceRate.Text).Replace(',', '.');
  Result := (LText = '') or (TryStrToFloat(LText, ARate, TFormatSettings.Invariant) and
    (ARate >= C_PRICE_RATE_MIN) and (ARate <= C_PRICE_RATE_MAX));
end;

function TfrmContractRevision.DataJson(APriceRate: Double): string;
var
  LJson: TJSONObject;
begin
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('ContractID', TJSONNumber.Create(FContractID));
    if cmbRevision.ItemIndex >= 0 then
      LJson.AddPair('SourceRevisionID',
        TJSONNumber.Create(Integer(NativeInt(cmbRevision.Items.Objects[cmbRevision.ItemIndex]))));
    LJson.AddPair('DateFrom', IsoDate(dtpDateFrom));
    LJson.AddPair('DateTo', IsoDate(dtpDateTo));
    LJson.AddPair('SalesFrom', IsoDate(dtpSalesFrom));
    LJson.AddPair('SalesTo', IsoDate(dtpSalesTo));
    if dtpSigned.Checked then
      LJson.AddPair('Signed', IsoDate(dtpSigned));
    LJson.AddPair('Notes', Trim(edtNotes.Text));
    LJson.AddPair('PriceRate', TJSONNumber.Create(APriceRate));
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

procedure TfrmContractRevision.btnSaveClick(Sender: TObject);
var
  LRate: Double;
begin
  if FBusy or not FEntryOpen then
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

procedure TfrmContractRevision.StartSave(const ADataJson: string);
var
  LClient: THVApiClient;
  LDataJson: string;
  LSelf: TfrmContractRevision;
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
        LID := LClient.EntitySave(C_ENTITY_REVISIONS, C_NO_ID, LDataJson);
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

procedure TfrmContractRevision.SaveFinished(AID: Integer; const AError: string);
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
