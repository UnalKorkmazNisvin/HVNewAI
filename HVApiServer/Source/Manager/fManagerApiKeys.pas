unit fManagerApiKeys;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Mask,
  uApiKeyRepository;

type
  /// Entegratör anahtarları: üretme, listeleme, iptal. Yükseltilmiş (yönetici) süreçte açılır; veritabanı bağlantısı
  /// hazır olmalıdır (uManagerActions). Anahtarın kendisi yalnızca üretildiği anda görünür, sonradan okunamaz.
  TfrmManagerApiKeys = class(TForm)
    lvKeys: TListView;
    btnRevoke: TButton;
    grpNew: TGroupBox;
    lblOperator: TLabel;
    cbxOperator: TComboBox;
    edtName: TLabeledEdit;
    edtPerMinute: TLabeledEdit;
    chkExpires: TCheckBox;
    dtpExpires: TDateTimePicker;
    btnCreate: TButton;
    lblNewKey: TLabel;
    edtNewKey: TEdit;
    btnCopy: TButton;
    btnClose: TButton;
    procedure FormCreate(Sender: TObject);
    procedure btnCopyClick(Sender: TObject);
    procedure btnCreateClick(Sender: TObject);
    procedure btnRevokeClick(Sender: TObject);
    procedure chkExpiresClick(Sender: TObject);
    procedure lvKeysSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
  strict private
    FKeys: TArray<TApiKeyRow>;
    FOperators: TArray<TApiKeyOperator>;
    function CurrentUser: string;
    function DateText(AValue: TDateTime): string;
    function ReadExpiry: TDateTime;
    function ReadName: string;
    function ReadPerMinute: Integer;
    function SelectedOperatorID: Integer;
    procedure LoadKeys;
    procedure LoadOperators;
  end;

implementation

{$R *.dfm}

uses
  System.DateUtils,
  System.UITypes,
  Vcl.Clipbrd,
  Vcl.Dialogs,
  FireDAC.Comp.Client,
  uApiDatabase,
  uApiKeys;

const
  C_DEFAULT_PER_MINUTE = 6000;
  C_MAX_NAME = 100;
  C_MAX_PER_MINUTE = 1000000;
  C_DATE_FORMAT = 'dd.mm.yyyy hh:nn';
  C_STATES: array [0 .. 2] of string = ('Active', 'Revoked', 'Expired');

procedure TfrmManagerApiKeys.FormCreate(Sender: TObject);
begin
  edtPerMinute.Text := C_DEFAULT_PER_MINUTE.ToString;
  dtpExpires.Date := IncYear(Date);
  LoadOperators;
  LoadKeys;
end;

function TfrmManagerApiKeys.CurrentUser: string;
begin
  Result := GetEnvironmentVariable('USERDOMAIN') + '\' + GetEnvironmentVariable('USERNAME');
end;

function TfrmManagerApiKeys.DateText(AValue: TDateTime): string;
begin
  Result := '';
  if AValue > 0 then
    Result := FormatDateTime(C_DATE_FORMAT, TTimeZone.Local.ToLocalTime(AValue));
end;

procedure TfrmManagerApiKeys.LoadOperators;
var
  LConnection: TFDConnection;
  LIndex: Integer;
  LRepository: TApiKeyRepository;
begin
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TApiKeyRepository.Create(LConnection);
    try
      FOperators := LRepository.ListOperators;
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
  cbxOperator.Items.BeginUpdate;
  try
    cbxOperator.Items.Clear;
    for LIndex := 0 to High(FOperators) do
      cbxOperator.Items.Add(Format('%s (%d)', [FOperators[LIndex].OperatorName, FOperators[LIndex].OperatorID]));
  finally
    cbxOperator.Items.EndUpdate;
  end;
end;

procedure TfrmManagerApiKeys.LoadKeys;
var
  LConnection: TFDConnection;
  LIndex: Integer;
  LItem: TListItem;
  LRepository: TApiKeyRepository;
begin
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TApiKeyRepository.Create(LConnection);
    try
      FKeys := LRepository.List;
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
  lvKeys.Items.BeginUpdate;
  try
    lvKeys.Items.Clear;
    for LIndex := 0 to High(FKeys) do
    begin
      LItem := lvKeys.Items.Add;
      LItem.Caption := FKeys[LIndex].OperatorName;
      LItem.SubItems.Add(FKeys[LIndex].KeyName);
      LItem.SubItems.Add(FKeys[LIndex].KeyHint + '...');
      LItem.SubItems.Add(FKeys[LIndex].PerMinute.ToString);
      LItem.SubItems.Add(DateText(FKeys[LIndex].CreatedAt));
      LItem.SubItems.Add(DateText(FKeys[LIndex].ExpiresAt));
      LItem.SubItems.Add(DateText(FKeys[LIndex].LastUsedAt));
      LItem.SubItems.Add(C_STATES[FKeys[LIndex].State]);
    end;
  finally
    lvKeys.Items.EndUpdate;
  end;
  btnRevoke.Enabled := False;
end;

function TfrmManagerApiKeys.SelectedOperatorID: Integer;
begin
  if cbxOperator.ItemIndex < 0 then
    raise Exception.Create('Select the operator.');
  Result := FOperators[cbxOperator.ItemIndex].OperatorID;
end;

/// Seçilen günün sonu (UTC); 0: süresiz
function TfrmManagerApiKeys.ReadExpiry: TDateTime;
begin
  Result := 0;
  if chkExpires.Checked then
  begin
    if DateOf(dtpExpires.Date) < Date then
      raise Exception.Create('The expiry date is in the past.');
    Result := TTimeZone.Local.ToUniversalTime(IncDay(DateOf(dtpExpires.Date)));
  end;
end;

function TfrmManagerApiKeys.ReadName: string;
begin
  Result := Trim(edtName.Text);
  if (Result = '') or (Length(Result) > C_MAX_NAME) then
    raise Exception.CreateFmt('Enter the name of the integrator (at most %d characters).', [C_MAX_NAME]);
end;

function TfrmManagerApiKeys.ReadPerMinute: Integer;
begin
  Result := StrToIntDef(Trim(edtPerMinute.Text), 0);
  if (Result < 1) or (Result > C_MAX_PER_MINUTE) then
    raise Exception.CreateFmt('Requests per minute must be between 1 and %d.', [C_MAX_PER_MINUTE]);
end;

procedure TfrmManagerApiKeys.btnCreateClick(Sender: TObject);
var
  LConnection: TFDConnection;
  LExpiry: TDateTime;
  LKey: string;
  LName: string;
  LOperatorID: Integer;
  LPerMinute: Integer;
  LRepository: TApiKeyRepository;
begin
  LOperatorID := SelectedOperatorID;
  LName := ReadName;
  LPerMinute := ReadPerMinute;
  LExpiry := ReadExpiry;
  LKey := TApiKeys.Generate;
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TApiKeyRepository.Create(LConnection);
    try
      LRepository.Add(LOperatorID, LName, LKey, LPerMinute, LExpiry, CurrentUser);
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
  edtNewKey.Text := LKey;
  btnCopy.Enabled := True;
  edtName.Clear;
  LoadKeys;
end;

procedure TfrmManagerApiKeys.btnCopyClick(Sender: TObject);
begin
  Clipboard.AsText := edtNewKey.Text;
end;

procedure TfrmManagerApiKeys.btnRevokeClick(Sender: TObject);
var
  LConnection: TFDConnection;
  LKey: TApiKeyRow;
  LRepository: TApiKeyRepository;
begin
  if lvKeys.Selected = nil then
    Exit;
  LKey := FKeys[lvKeys.Selected.Index];
  if MessageDlg(Format('Revoke the key "%s" (%s)? The integrator loses access within about 30 seconds. '
    + 'This cannot be undone.',
    [LKey.KeyName, LKey.OperatorName]), mtWarning, [mbYes, mbNo], 0, mbNo) = mrYes then
  begin
    LConnection := TApiDatabase.NewConnection;
    try
      LRepository := TApiKeyRepository.Create(LConnection);
      try
        LRepository.Revoke(LKey.ApiKeyID, CurrentUser);
      finally
        LRepository.Free;
      end;
    finally
      LConnection.Free;
    end;
    LoadKeys;
  end;
end;

procedure TfrmManagerApiKeys.chkExpiresClick(Sender: TObject);
begin
  dtpExpires.Enabled := chkExpires.Checked;
end;

procedure TfrmManagerApiKeys.lvKeysSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  btnRevoke.Enabled := Selected and (FKeys[Item.Index].State = 0);
end;

end.
