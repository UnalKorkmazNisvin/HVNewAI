unit fContractRow;

interface

uses
  System.JSON,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  uFieldPanel;

type
  /// Penceredeki bir alan; Name kaydın alanı ve yordamın parametresidir.
  TContractRowField = record
    Name: string;
    Caption: string;
    Kind: TFieldKind;
    Width: Integer;
    MaxLength: Integer;
    Choices: TArray<TFieldChoice>;
    constructor Create(const AName: string; const ACaption: string; AKind: TFieldKind; AWidth: Integer;
      AMaxLength: Integer = 0);
    constructor CreateChoice(const AName: string; const ACaption: string; AWidth: Integer;
      const AChoices: TArray<TFieldChoice>);
    /// Listede 0 numaralı seçenek var mı (ör. Own Prices); varsa 0 da kayda yazılır.
    function HasNone: Boolean;
  end;

  /// Kontratın bir satırı: revizyon, dönem, paylaşım ya da iptal koşulu.
  TContractRowSetup = record
    Title: string;
    Entity: string;
    /// 0: yeni satır
    ID: Integer;
    /// Yeni satırın bağlı olduğu kayıt (ör. ContractID)
    ParentField: string;
    ParentID: Integer;
    Fields: TArray<TContractRowField>;
    /// Çok satırlı metin alanı; boşsa kutu gösterilmez.
    MemoField: string;
    MemoCaption: string;
    /// Alanların değerleri (JSON nesnesi); düzenlemede RowVersion da buradan okunur.
    Values: string;
    /// Kullanıcıya gösterilmeden kayıtla giden alanlar (JSON nesnesi; ör. bilet iptalinde Status); boş olabilir.
    Extra: string;
    /// Boş saat null yerine '' gider: sunucu null'ı "değişmedi", ''ı "saat silindi" sayar (transfer planı).
    ClearTimes: Boolean;
    /// Kontrat girişi açık mı ('ContractEntryOpen'); değilse pencere açılır, kayıt kapalıdır.
    EntryOpen: Boolean;
  end;

  /// Kontrat satırlarının ortak kayıt penceresi: alanlar TContractRowSetup'tan kurulur (uContractRows), kayıt
  /// entities ucuyla yapılır. Seçilmemiş liste gönderilmez: sunucu kayıtlı ya da varsayılan değeri kullanır.
  TfrmContractRow = class(TForm)
    lblMemo: TLabel;
    mmoText: TMemo;
    pnlFooter: TPanel;
    lblInfo: TLabel;
    btnSave: TButton;
    btnCancel: TButton;
    procedure btnSaveClick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  strict private
    FBusy: Boolean;
    FFields: TFieldPanel;
    FResultID: Integer;
    FRowVersion: string;
    FSetup: TContractRowSetup;
    function DataJson: string;
    procedure LoadValues;
    procedure SaveFinished(AID: Integer; const AError: string);
    procedure Setup(const ASetup: TContractRowSetup);
    procedure SizeForm;
    procedure StartSave(const ADataJson: string);
    procedure UpdateState;
  public
    /// Kaydedilen satırın numarasını döndürür; vazgeçilirse 0.
    class function Execute(const ASetup: TContractRowSetup): Integer; static;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows,
  System.SysUtils,
  System.Threading,
  uApiClient,
  uAppContext,
  uAppTheme,
  uJsonHelper,
  uLocalizer,
  uNavPane;

const
  C_CAP_LOADING       = 23713;   // Loading...
  C_FIELD_ROW_VERSION = 'RowVersion';
  C_BASE_PPI          = 96;
  C_MARGIN            = 12;
  C_MEMO_HEIGHT       = 190;
  C_MEMO_TITLE        = 22;
  C_NO_ID             = 0;

{ TContractRowField }

constructor TContractRowField.Create(const AName: string; const ACaption: string; AKind: TFieldKind; AWidth: Integer;
  AMaxLength: Integer);
begin
  Name      := AName;
  Caption   := ACaption;
  Kind      := AKind;
  Width     := AWidth;
  MaxLength := AMaxLength;
  Choices   := nil;
end;

constructor TContractRowField.CreateChoice(const AName: string; const ACaption: string; AWidth: Integer;
  const AChoices: TArray<TFieldChoice>);
begin
  Create(AName, ACaption, fkChoice, AWidth);
  Choices := AChoices;
end;

function TContractRowField.HasNone: Boolean;
var
  LChoice: TFieldChoice;
begin
  Result := False;
  for LChoice in Choices do
    Result := Result or (LChoice.ID = 0);
end;

{ TfrmContractRow }

class function TfrmContractRow.Execute(const ASetup: TContractRowSetup): Integer;
var
  LForm: TfrmContractRow;
begin
  LForm := TfrmContractRow.Create(Application);
  try
    LForm.Setup(ASetup);
    if LForm.ShowModal = mrOk then
      Result := LForm.FResultID
    else
      Result := C_NO_ID;
  finally
    LForm.Free;
  end;
end;

procedure TfrmContractRow.Setup(const ASetup: TContractRowSetup);
var
  LField: TContractRowField;
begin
  FSetup := ASetup;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlFooter, C_NAV_COLOR_CONTENT);
  Color              := C_NAV_COLOR_CONTENT;
  Caption            := FSetup.Title;
  lblMemo.Caption    := FSetup.MemoCaption;
  lblMemo.Visible    := FSetup.MemoField <> '';
  mmoText.Visible    := lblMemo.Visible;
  lblMemo.Font.Color := C_NAV_COLOR_SUBTLE;
  lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
  // Alanların dizilişi pencerenin genişliğine bağlıdır.
  HandleNeeded;
  FFields            := TFieldPanel.CreateIn(Self, Self, alTop, nil);
  FFields.TabOrder   := 0;
  for LField in FSetup.Fields do
  begin
    FFields.Add(LField.Name, LField.Caption, LField.Kind, LField.Width, LField.MaxLength);
    if LField.Kind = fkChoice then
      FFields.SetChoices(LField.Name, LField.Choices);
  end;
  FFields.Arrange;
  LoadValues;
  SizeForm;
  if not FSetup.EntryOpen then
    lblInfo.Caption := TLocalizer.Text('Contracts.EntryClosed',
      'Contracts are still entered in the old system. The record cannot be saved yet.');
  UpdateState;
end;

procedure TfrmContractRow.LoadValues;
var
  LRoot: TJSONValue;
begin
  LRoot := TJSONObject.ParseJSONValue(FSetup.Values);
  try
    if LRoot is TJSONObject then
    begin
      FFields.LoadRow(TJSONObject(LRoot));
      FRowVersion := TJsonHelper.Str(TJSONObject(LRoot), C_FIELD_ROW_VERSION);
      if FSetup.MemoField <> '' then
        mmoText.Text := AdjustLineBreaks(TJsonHelper.Str(TJSONObject(LRoot), FSetup.MemoField));
    end;
  finally
    LRoot.Free;
  end;
end;

// Pencere alanların yüksekliğine göre açılır.
procedure TfrmContractRow.SizeForm;
var
  LMargin: Integer;
  LTop: Integer;
begin
  LMargin := MulDiv(C_MARGIN, CurrentPPI, C_BASE_PPI);
  LTop    := FFields.Height;
  if mmoText.Visible then
  begin
    lblMemo.SetBounds(LMargin, LTop, ClientWidth - 2 * LMargin, lblMemo.Height);
    Inc(LTop, MulDiv(C_MEMO_TITLE, CurrentPPI, C_BASE_PPI));
    mmoText.SetBounds(LMargin, LTop, ClientWidth - 2 * LMargin, MulDiv(C_MEMO_HEIGHT, CurrentPPI, C_BASE_PPI));
    Inc(LTop, mmoText.Height + LMargin);
  end;
  ClientHeight := LTop + pnlFooter.Height;
end;

procedure TfrmContractRow.UpdateState;
begin
  btnSave.Enabled   := FSetup.EntryOpen and not FBusy;
  btnCancel.Enabled := not FBusy;
end;

procedure TfrmContractRow.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

function TfrmContractRow.DataJson: string;
var
  LExtra: TJSONValue;
  LField: TContractRowField;
  LJson: TJSONObject;
  LPair: TJSONPair;
  LVersion: Int64;
begin
  LExtra := nil;
  LJson  := TJSONObject.Create;
  try
    FFields.WriteTo(LJson);
    for LField in FSetup.Fields do
    begin
      if (LField.Kind = fkChoice) and not LField.HasNone and (FFields.ChoiceID(LField.Name) = C_NO_ID) then
        LJson.RemovePair(LField.Name).Free
      else if FSetup.ClearTimes and (LField.Kind = fkTime) and (LJson.GetValue(LField.Name) is TJSONNull) then
      begin
        LJson.RemovePair(LField.Name).Free;
        LJson.AddPair(LField.Name, '');
      end;
    end;
    if FSetup.MemoField <> '' then
      LJson.AddPair(FSetup.MemoField, TrimRight(mmoText.Text));
    if (FSetup.ID = C_NO_ID) and (FSetup.ParentField <> '') then
      LJson.AddPair(FSetup.ParentField, TJSONNumber.Create(FSetup.ParentID));
    if (FSetup.ID <> C_NO_ID) and TryStrToInt64(FRowVersion, LVersion) then
      LJson.AddPair(C_FIELD_ROW_VERSION, TJSONNumber.Create(LVersion));
    if FSetup.Extra <> '' then
      LExtra := TJSONObject.ParseJSONValue(FSetup.Extra);
    if LExtra is TJSONObject then
    begin
      for LPair in TJSONObject(LExtra) do
        LJson.AddPair(TJSONPair(LPair.Clone));
    end;
    Result := LJson.ToJSON;
  finally
    LExtra.Free;
    LJson.Free;
  end;
end;

procedure TfrmContractRow.btnSaveClick(Sender: TObject);
var
  LMessage: string;
begin
  if FBusy or not FSetup.EntryOpen then
    Exit;
  if FFields.TryValidate(LMessage) then
    StartSave(DataJson)
  else
    lblInfo.Caption := LMessage;
end;

procedure TfrmContractRow.StartSave(const ADataJson: string);
var
  LClient: THVApiClient;
  LDataJson: string;
  LEntity: string;
  LRowID: Integer;
  LSelf: TfrmContractRow;
begin
  LClient   := TAppContext.Client;
  LDataJson := ADataJson;
  LEntity   := FSetup.Entity;
  LRowID    := FSetup.ID;
  LSelf     := Self;
  FBusy     := True;
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  UpdateState;
  TTask.Run(
    procedure
    var
      LError: string;
      LSavedID: Integer;
    begin
      LError   := '';
      LSavedID := C_NO_ID;
      try
        LSavedID := LClient.EntitySave(LEntity, LRowID, LDataJson);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.SaveFinished(LSavedID, LError);
        end);
    end);
end;

procedure TfrmContractRow.SaveFinished(AID: Integer; const AError: string);
begin
  FBusy           := False;
  lblInfo.Caption := AError;
  lblInfo.Hint    := AError;
  UpdateState;
  if AError = '' then
  begin
    FResultID   := AID;
    ModalResult := mrOk;
  end;
end;

end.
