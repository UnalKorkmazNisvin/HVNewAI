unit fPermissions;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids;

type
  /// Yetkinin sahibi: profil (Type 1021) ya da kullanıcı (Type 1031).
  TPermissionOwner = record
    ID: Integer;
    Name: string;
    IconID: Integer;
  end;

  /// Yetki verilebilen form ya da rapor ([system].[System], Type 1013 / 1014).
  TPermissionItem = record
    FormID: Integer;
    SysType: Integer;
    ProductID: Integer;
    ModuleID: Integer;
    Name: string;
    IconID: Integer;
    ProductName: string;
    ModuleName: string;
  end;

  /// Seçili sahibin bir form için [system].[UsersGrants] satırı.
  TPermissionGrant = record
    GrantsID: Integer;
    ProductID: Integer;
    ModuleID: Integer;
    GroupID: Integer;
    SysType: Integer;
    Details: string;
    Level: Integer;
    DeleteLevel: Integer;
    ReportLevel: Integer;
    Status: Integer;
  end;

  /// Profil ve kullanıcı yetkileri ekranı. İkisi de [system].[UsersGrants] tablosuna yazar:
  ///   Profile Permissions  Type 1021, [User] = profilin numarası ([system].[System], Type 1021)
  ///   User Permissions     Type 1031, [User] = kullanıcının numarası (UsersID)
  /// Solda sahipler, sağda YALNIZCA seçili sahibin yetki satırı olan formlar ve raporlar görünür.
  /// Yeni bir forma yetki vermek için "All forms" kutusu işaretlenir: tüm formlar ve raporlar listelenir.
  /// Bir satır seçilir, seviye kutusundan seviye seçilir ve Apply ile kaydedilir:
  ///   satır yoksa eklenir, varsa güncellenir, "No access" seçilirse silinir (Active = 9).
  /// Seviyeler kümülatiftir (Update yetkisi olan Create ve Read de yapar). Kullanıcı satırı, aynı
  /// formdaki profil satırını ezer; burada yalnızca seçili sahibin kendi satırları görünür.
  /// Formun Tag değeri çalışma anında FormID yapılır (başlık ve yetki); kayıtlar sunucudaki
  /// "entities" uçlarıyla okunur ve yazılır, yetki denetimi sunucudadır.
  TfrmPermissions = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    pnlOwners: TPanel;
    edtOwnerSearch: TEdit;
    lstOwners: TListBox;
    pnlForms: TPanel;
    pnlTools: TPanel;
    edtFormSearch: TEdit;
    lblLevel: TLabel;
    cbxLevel: TComboBox;
    btnApply: TButton;
    btnClose: TButton;
    chkShowAll: TCheckBox;
    grdForms: TStringGrid;
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormDestroy(Sender: TObject);
    procedure edtOwnerSearchChange(Sender: TObject);
    procedure lstOwnersClick(Sender: TObject);
    procedure edtFormSearchChange(Sender: TObject);
    procedure grdFormsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
    procedure btnApplyClick(Sender: TObject);
    procedure btnCloseClick(Sender: TObject);
    procedure chkShowAllClick(Sender: TObject);
  strict private
    FBusy: Boolean;
    FGrantType: Integer;
    FGrants: TDictionary<Integer, TPermissionGrant>;
    FItems: TArray<TPermissionItem>;
    FOwnerID: Integer;
    /// Sahip listesinde seçili satır (istek sürerken yapılan seçim buna geri alınır) ve
    /// listedeki satırların ikon numaraları (liste sırasıyla).
    FOwnerIndex: Integer;
    FOwnerIcons: TArray<Integer>;
    /// Formlardan / sahiplerden en az birinin ikonu var: adların başında ikon yeri ayrılır.
    FItemsHaveIcons: Boolean;
    FOwnersHaveIcons: Boolean;
    FOwners: TArray<TPermissionOwner>;
    /// Grid satırlarının FItems içindeki sıra numaraları.
    FRowItems: TArray<Integer>;
    procedure BaseLoaded(const AOwnersJson: string; const ASystemJson: string);
    procedure FillLevelCombo(ARow: Integer);
    procedure FillOwnerList;
    procedure FillGrid;
    procedure DrawIcon(ACanvas: TCanvas; const ARect: TRect; AIconID: Integer);
    procedure grdFormsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure lstOwnersDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure GrantsLoaded(const AJson: string);
    function GrantJson(const AItem: TPermissionItem; ALevel: Integer): string;
    function LevelName(ALevel: Integer): string;
    procedure LoadBase;
    procedure LoadGrants;
    procedure ParseOwners(const AJson: string);
    procedure ParseSystem(const AJson: string);
    procedure RunTask(const AWork: TFunc<string>; const ADone: TProc<string>);
    function RowItem(ARow: Integer; out AItem: TPermissionItem): Boolean;
    procedure SetBusy(ABusy: Boolean);
    procedure Setup(AGrantType: Integer; AFormID: Integer; const ATitle: string);
  public
    /// AGrantType: C_GRANT_TYPE_PROFILE (1021) ya da C_GRANT_TYPE_USER (1031).
    class procedure Open(AGrantType: Integer; AFormID: Integer; const ATitle: string); static;
    /// Ekranı AParent içine gömülü açar; modül ana formu kullanır. Dönen formun sahibi AParent'tır;
    /// çağıran, Busy True iken formu serbest bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AGrantType: Integer; AFormID: Integer;
      const ATitle: string): TfrmPermissions; static;
    /// Sunucudan yanıt bekleniyor.
    property Busy: Boolean read FBusy;
  end;

const
  C_GRANT_TYPE_PROFILE = 1021;
  C_GRANT_TYPE_USER    = 1031;

implementation

{$R *.dfm}

uses
  System.JSON,
  System.Math,
  System.Threading,
  System.Types,
  Winapi.Messages,
  Vcl.Themes,
  uIconLibrary,
  uApiClient,
  uAppContext,
  uAppTheme,
  uJsonHelper,
  uLiveForms,
  uLocalizer,
  uUserGrants;

const
  C_ENTITY_SYSTEM = 'system';
  C_ENTITY_USERS  = 'users';
  C_ENTITY_GRANTS = 'usersgrants';

  C_SYS_TYPE_PRODUCT = 1011;
  C_SYS_TYPE_MODULE  = 1012;
  C_SYS_TYPE_FORM    = 1013;
  C_SYS_TYPE_REPORT  = 1014;

  C_LEVEL_NONE = 0;
  // Seviye kutusundaki sıra: az yetkiliden çok yetkiliye.
  C_FORM_LEVELS: array[0..5] of Integer =
    (C_GRANT_READ, C_GRANT_CREATE, C_GRANT_UPDATE, C_GRANT_DELETE, C_GRANT_SUPERVISOR, C_GRANT_ADMIN);
  C_REPORT_LEVELS: array[0..2] of Integer = (C_REPORT_PREVIEW, C_REPORT_EXPORT, C_REPORT_PERSONAL);

  C_STATUS_ACTIVE = 1;
  C_FIXED_ROWS    = 1;
  C_COL_ID        = 0;
  C_COL_KIND      = 1;
  C_COL_PRODUCT   = 2;
  C_COL_MODULE    = 3;
  C_COL_NAME      = 4;
  C_COL_LEVEL     = 5;
  C_COL_COUNT     = 6;
  // Çizilen satırlar (96 DPI ölçüleri)
  C_BASE_PPI     = 96;
  C_CELL_PAD     = 4;
  C_ICON_SIZE    = 16;
  C_ICON_GAP     = 6;
  C_OWNER_HEIGHT = 26;
  C_COL_WIDTHS: array[0..C_COL_COUNT - 1] of Integer = (70, 70, 150, 150, 260, 130);

class procedure TfrmPermissions.Open(AGrantType: Integer; AFormID: Integer; const ATitle: string);
var
  LForm: TfrmPermissions;
begin
  LForm := TfrmPermissions.Create(nil);
  try
    LForm.Setup(AGrantType, AFormID, ATitle);
    LForm.ShowModal;
  finally
    LForm.Free;
  end;
end;

class function TfrmPermissions.CreateEmbedded(AParent: TWinControl; AGrantType: Integer; AFormID: Integer;
  const ATitle: string): TfrmPermissions;
begin
  Result := TfrmPermissions.Create(AParent);
  try
    Result.BorderStyle      := bsNone;
    Result.Parent           := AParent;
    Result.Align            := alClient;
    Result.btnClose.Visible := False;
    Result.Setup(AGrantType, AFormID, ATitle);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

procedure TfrmPermissions.Setup(AGrantType: Integer; AFormID: Integer; const ATitle: string);
var
  LCol: Integer;
begin
  FGrantType := AGrantType;
  FGrants    := TDictionary<Integer, TPermissionGrant>.Create;
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag := AFormID;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  // Başlık çağıran tarafından çözülmüş gelir.
  Caption            := ATitle;
  lblTitle.Caption   := Caption;
  lblInfo.Font.Color := C_COLOR_TEXT_SECONDARY;
  grdForms.ColCount  := C_COL_COUNT;
  grdForms.RowCount  := C_FIXED_ROWS + 1;
  for LCol := 0 to C_COL_COUNT - 1 do
    grdForms.ColWidths[LCol] := C_COL_WIDTHS[LCol];
  grdForms.Cells[C_COL_ID, 0]      := TLocalizer.Text('Permissions.ColId', 'ID');
  grdForms.Cells[C_COL_KIND, 0]    := TLocalizer.Text('Permissions.ColKind', 'Kind');
  grdForms.Cells[C_COL_PRODUCT, 0] := TLocalizer.Text('Permissions.ColProduct', 'Product');
  grdForms.Cells[C_COL_MODULE, 0]  := TLocalizer.Text('Permissions.ColModule', 'Module');
  grdForms.Cells[C_COL_NAME, 0]    := TLocalizer.Text('Permissions.ColName', 'Form / report');
  grdForms.Cells[C_COL_LEVEL, 0]   := TLocalizer.Text('Permissions.ColLevel', 'Level');
  // Sahip listesi ve ad sütunu ikonlarıyla çizilir; ikon paketi yüklenemezse ikonsuz görünürler.
  FOwnerIndex              := -1;
  lstOwners.Style          := lbOwnerDrawFixed;
  lstOwners.ItemHeight     := MulDiv(C_OWNER_HEIGHT, CurrentPPI, C_BASE_PPI);
  lstOwners.OnDrawItem     := lstOwnersDrawItem;
  lstOwners.DoubleBuffered := True;
  grdForms.OnDrawCell      := grdFormsDrawCell;
  grdForms.DoubleBuffered  := True;
  try
    TIconLibrary.Load;
  except
    on E: Exception do
      lblInfo.Caption := E.Message;
  end;
  LoadBase;
end;

procedure TfrmPermissions.FormDestroy(Sender: TObject);
begin
  FGrants.Free;
end;

procedure TfrmPermissions.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Arka plandaki isteğin sonucu forma döneceği için istek sürerken form kapatılmaz.
  CanClose := not FBusy;
end;

procedure TfrmPermissions.SetBusy(ABusy: Boolean);
begin
  FBusy              := ABusy;
  // Sahip listesi kapatılıp açılmaz (her seçimde titreme yapıyordu); istek sürerken yapılan
  // seçim lstOwnersClick'te geri alınır.
  btnClose.Enabled   := not ABusy;
  // Kayıt sunucuda ayrıca denetlenir; düğme yalnızca yetkisi hiç olmayan kullanıcıya kapatılır.
  btnApply.Enabled   := not ABusy and (FOwnerID > 0) and TUserGrants.Can(Integer(Tag), gaCreate);
  if ABusy then
    lblInfo.Caption := TLocalizer.Text('Permissions.Working', 'Working...');
end;

// AWork arka planda çalışır ve arayüze dokunmaz; sonucu ana thread'de ADone'a verilir.
// Hata olursa ADone çağrılmaz, mesaj bilgi satırında gösterilir.
procedure TfrmPermissions.RunTask(const AWork: TFunc<string>; const ADone: TProc<string>);
var
  LTicket: Integer;
begin
  SetBusy(True);
  LTicket := TLiveForms.Ticket(Self);
  TTask.Run(
    procedure
    var
      LError: string;
      LResult: string;
    begin
      LError  := '';
      LResult := '';
      try
        LResult := AWork();
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if TLiveForms.IsLive(LTicket) then
          begin
            SetBusy(False);
            if LError <> '' then
              lblInfo.Caption := LError
            else
            begin
              lblInfo.Caption := '';
              ADone(LResult);
            end;
          end;
        end);
    end);
end;

// Sahipler (profiller ya da kullanıcılar) ile form ve rapor listesi bir kez yüklenir.
procedure TfrmPermissions.LoadBase;
var
  LClient: THVApiClient;
  LGrantType: Integer;
  LLanguage: string;
  LOwnersJson: string;
  LSystemJson: string;
begin
  LClient    := TAppContext.Client;
  LGrantType := FGrantType;
  LLanguage  := TLocalizer.Language;
  RunTask(
    function: string
    begin
      LSystemJson := LClient.EntityList(C_ENTITY_SYSTEM, Format('{"Language":"%s","Type":0}', [LLanguage]));
      if LGrantType = C_GRANT_TYPE_USER then
        LOwnersJson := LClient.EntityList(C_ENTITY_USERS, '{}')
      else
        // Profiller sistem tablosundadır; yukarıdaki listeden ayıklanır.
        LOwnersJson := LSystemJson;
      Result := '';
    end,
    procedure(AResult: string)
    begin
      BaseLoaded(LOwnersJson, LSystemJson);
    end);
end;

procedure TfrmPermissions.BaseLoaded(const AOwnersJson: string; const ASystemJson: string);
begin
  ParseSystem(ASystemJson);
  ParseOwners(AOwnersJson);
  FillOwnerList;
  FillGrid;
  lblInfo.Caption := Format(TLocalizer.Text('Permissions.Loaded', '%d owner(s), %d form(s) and report(s)'),
    [Length(FOwners), Length(FItems)]);
end;

function ItemName(AItem: TJSONObject): string;
begin
  // Kullanıcı dilindeki ad; yoksa İngilizcesi.
  Result := TJsonHelper.Str(AItem, 'NameUser');
  if Result = '' then
    Result := TJsonHelper.Str(AItem, 'NameEN');
end;

// Sistem listesinden formları ve raporları ayıklar; ürün ve modül adlarını aynı listeden bulur.
procedure TfrmPermissions.ParseSystem(const AJson: string);
var
  LCount: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LNames: TDictionary<Integer, string>;
  LType: Integer;
begin
  FItems := nil;
  LNames := TDictionary<Integer, string>.Create;
  try
    LJson := TJSONObject.ParseJSONValue(AJson);
    try
      LItems := nil;
      if LJson is TJSONObject then
        LItems := TJsonHelper.Find(TJSONObject(LJson), 'items');
      if LItems is TJSONArray then
      begin
        LCount := 0;
        SetLength(FItems, TJSONArray(LItems).Count);
        for LIndex := 0 to TJSONArray(LItems).Count - 1 do
        begin
          if TJSONArray(LItems).Items[LIndex] is TJSONObject then
          begin
            LItem := TJSONObject(TJSONArray(LItems).Items[LIndex]);
            LType := TJsonHelper.Int(LItem, 'Type');
            if (LType = C_SYS_TYPE_PRODUCT) or (LType = C_SYS_TYPE_MODULE) then
              LNames.AddOrSetValue(TJsonHelper.Int(LItem, 'SystemID'), ItemName(LItem))
            else if (LType = C_SYS_TYPE_FORM) or (LType = C_SYS_TYPE_REPORT) then
            begin
              FItems[LCount].FormID    := TJsonHelper.Int(LItem, 'SystemID');
              FItems[LCount].SysType   := LType;
              FItems[LCount].ProductID := TJsonHelper.Int(LItem, 'Product');
              FItems[LCount].ModuleID  := TJsonHelper.Int(LItem, 'Module');
              FItems[LCount].Name      := ItemName(LItem);
              FItems[LCount].IconID    := TJsonHelper.Int(LItem, 'IconID');
              FItemsHaveIcons          := FItemsHaveIcons or (FItems[LCount].IconID > 0);
              Inc(LCount);
            end;
          end;
        end;
        SetLength(FItems, LCount);
      end;
    finally
      LJson.Free;
    end;
    for LIndex := 0 to High(FItems) do
    begin
      if not LNames.TryGetValue(FItems[LIndex].ProductID, FItems[LIndex].ProductName) then
        FItems[LIndex].ProductName := '';
      if not LNames.TryGetValue(FItems[LIndex].ModuleID, FItems[LIndex].ModuleName) then
        FItems[LIndex].ModuleName := '';
    end;
  finally
    LNames.Free;
  end;
end;

// Kullanıcı yetkilerinde sahipler kullanıcılardır; profil yetkilerinde sistem tablosundaki profiller.
procedure TfrmPermissions.ParseOwners(const AJson: string);
var
  LCount: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LJson: TJSONValue;
begin
  FOwners := nil;
  LJson   := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LJson is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LJson), 'items');
    if LItems is TJSONArray then
    begin
      LCount := 0;
      SetLength(FOwners, TJSONArray(LItems).Count);
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
        begin
          LItem := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          if FGrantType = C_GRANT_TYPE_USER then
          begin
            FOwners[LCount].ID   := TJsonHelper.Int(LItem, 'UsersID');
            FOwners[LCount].Name := Format('%s (%s)',
              [TJsonHelper.Str(LItem, 'FullName'), TJsonHelper.Str(LItem, 'LoginName')]);
            FOwners[LCount].IconID := TJsonHelper.Int(LItem, 'IconID');
            FOwnersHaveIcons       := FOwnersHaveIcons or (FOwners[LCount].IconID > 0);
            Inc(LCount);
          end
          else if TJsonHelper.Int(LItem, 'Type') = C_GRANT_TYPE_PROFILE then
          begin
            FOwners[LCount].ID   := TJsonHelper.Int(LItem, 'SystemID');
            FOwners[LCount].Name   := ItemName(LItem);
            FOwners[LCount].IconID := TJsonHelper.Int(LItem, 'IconID');
            FOwnersHaveIcons       := FOwnersHaveIcons or (FOwners[LCount].IconID > 0);
            Inc(LCount);
          end;
        end;
      end;
      SetLength(FOwners, LCount);
    end;
  finally
    LJson.Free;
  end;
end;

// Sahip listesini arama metnine göre doldurur; numara, öğenin Objects alanında tutulur.
procedure TfrmPermissions.FillOwnerList;
var
  LFilter: string;
  LIndex: Integer;
begin
  LFilter     := Trim(edtOwnerSearch.Text).ToUpper;
  FOwnerIcons := nil;
  FOwnerIndex := -1;
  lstOwners.Items.BeginUpdate;
  try
    lstOwners.Items.Clear;
    for LIndex := 0 to High(FOwners) do
    begin
      if (LFilter = '') or FOwners[LIndex].Name.ToUpper.Contains(LFilter) then
      begin
        lstOwners.Items.AddObject(FOwners[LIndex].Name, TObject(NativeInt(FOwners[LIndex].ID)));
        FOwnerIcons := FOwnerIcons + [FOwners[LIndex].IconID];
        // Liste yeniden dolarken seçili sahip yerinde kalır.
        if FOwners[LIndex].ID = FOwnerID then
          FOwnerIndex := lstOwners.Items.Count - 1;
      end;
    end;
    lstOwners.ItemIndex := FOwnerIndex;
  finally
    lstOwners.Items.EndUpdate;
  end;
end;

// İkonu AIconID olan ikonu ARect'in solunda, dikeyde ortalı çizer (ikon listesi: TIconLibrary).
procedure TfrmPermissions.DrawIcon(ACanvas: TCanvas; const ARect: TRect; AIconID: Integer);
var
  LSize: Integer;
  LTop: Integer;
begin
  if not TIconLibrary.IsLoaded or (AIconID <= 0) or (AIconID >= TIconLibrary.Count) then
    Exit;
  LSize := MulDiv(C_ICON_SIZE, CurrentPPI, C_BASE_PPI);
  LTop  := ARect.Top + (ARect.Height - LSize) div 2;
  TIconLibrary.Collection.Draw(ACanvas, TRect.Create(ARect.Left, LTop, ARect.Left + LSize, LTop + LSize),
    AIconID, True);
end;

// Sahip listesi satırı: (varsa) ikon + ad.
procedure TfrmPermissions.lstOwnersDrawItem(Control: TWinControl; Index: Integer; Rect: TRect;
  State: TOwnerDrawState);
var
  LCanvas: TCanvas;
  LText: string;
  LTextRect: TRect;
begin
  LCanvas := lstOwners.Canvas;
  if odSelected in State then
  begin
    LCanvas.Brush.Color := StyleServices.GetSystemColor(clHighlight);
    LCanvas.Font.Color  := StyleServices.GetSystemColor(clHighlightText);
  end
  else
  begin
    LCanvas.Brush.Color := StyleServices.GetSystemColor(clWindow);
    LCanvas.Font.Color  := StyleServices.GetSystemColor(clWindowText);
  end;
  LCanvas.Brush.Style := bsSolid;
  LCanvas.FillRect(Rect);
  LTextRect := Rect;
  Inc(LTextRect.Left, MulDiv(C_CELL_PAD, CurrentPPI, C_BASE_PPI));
  Dec(LTextRect.Right, MulDiv(C_CELL_PAD, CurrentPPI, C_BASE_PPI));
  if FOwnersHaveIcons then
  begin
    if (Index >= 0) and (Index <= High(FOwnerIcons)) then
      DrawIcon(LCanvas, LTextRect, FOwnerIcons[Index]);
    Inc(LTextRect.Left, MulDiv(C_ICON_SIZE + C_ICON_GAP, CurrentPPI, C_BASE_PPI));
  end;
  LText := '';
  if (Index >= 0) and (Index < lstOwners.Items.Count) then
    LText := lstOwners.Items[Index];
  LCanvas.Brush.Style := bsClear;
  DrawText(LCanvas.Handle, PChar(LText), Length(LText), LTextRect,
    DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

// Ad sütunu: (varsa) ikon + form / rapor adı. Hücrenin metni boş bırakılır; zemini grid boyar.
procedure TfrmPermissions.grdFormsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LItem: TPermissionItem;
  LTextRect: TRect;
begin
  if (ACol <> C_COL_NAME) or (ARow < C_FIXED_ROWS) or not RowItem(ARow, LItem) then
    Exit;
  LTextRect := ARect;
  Inc(LTextRect.Left, MulDiv(C_CELL_PAD, CurrentPPI, C_BASE_PPI));
  Dec(LTextRect.Right, MulDiv(C_CELL_PAD, CurrentPPI, C_BASE_PPI));
  if FItemsHaveIcons then
  begin
    DrawIcon(grdForms.Canvas, LTextRect, LItem.IconID);
    Inc(LTextRect.Left, MulDiv(C_ICON_SIZE + C_ICON_GAP, CurrentPPI, C_BASE_PPI));
  end;
  grdForms.Canvas.Brush.Style := bsClear;
  if gdSelected in AState then
    grdForms.Canvas.Font.Color := StyleServices.GetSystemColor(clHighlightText)
  else
    grdForms.Canvas.Font.Color := StyleServices.GetSystemColor(clWindowText);
  DrawText(grdForms.Canvas.Handle, PChar(LItem.Name), Length(LItem.Name), LTextRect,
    DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

function TfrmPermissions.LevelName(ALevel: Integer): string;
begin
  case ALevel of
    C_GRANT_ADMIN:      Result := TLocalizer.Caption(ALevel, 'Admin');
    C_GRANT_SUPERVISOR: Result := TLocalizer.Caption(ALevel, 'Supervisor');
    C_GRANT_DELETE:     Result := TLocalizer.Caption(ALevel, 'Delete');
    C_GRANT_UPDATE:     Result := TLocalizer.Caption(ALevel, 'Update');
    C_GRANT_CREATE:     Result := TLocalizer.Caption(ALevel, 'Create');
    C_GRANT_READ:       Result := TLocalizer.Caption(ALevel, 'Read');
    C_REPORT_PREVIEW:   Result := TLocalizer.Caption(ALevel, 'Preview');
    C_REPORT_EXPORT:    Result := TLocalizer.Caption(ALevel, 'Export');
    C_REPORT_PERSONAL:  Result := TLocalizer.Caption(ALevel, 'Personal data');
  else
    Result := '';
  end;
end;

// Formları ve raporları arama metnine göre grid'e yazar; seçili sahibin seviyesi son sütundadır.
procedure TfrmPermissions.FillGrid;
var
  LCount: Integer;
  LFilter: string;
  LGrant: TPermissionGrant;
  LIndex: Integer;
  LItem: TPermissionItem;
  LRow: Integer;
begin
  LFilter := Trim(edtFormSearch.Text).ToUpper;
  LCount  := 0;
  // Satırlar yazılırken grid yeniden çizilmez; iş bitince tek seferde çizilir (titreme olmaz).
  grdForms.Perform(WM_SETREDRAW, 0, 0);
  try
    SetLength(FRowItems, Length(FItems));
    grdForms.RowCount := Max(C_FIXED_ROWS + 1, Length(FItems) + C_FIXED_ROWS);
    for LIndex := 0 to High(FItems) do
    begin
      LItem := FItems[LIndex];
      // Kutu işaretli değilse yalnızca seçili sahibin yetki satırı olan formlar listelenir.
      if (chkShowAll.Checked or FGrants.ContainsKey(LItem.FormID)) and
        ((LFilter = '') or LItem.Name.ToUpper.Contains(LFilter) or LItem.ProductName.ToUpper.Contains(LFilter) or
        LItem.ModuleName.ToUpper.Contains(LFilter) or IntToStr(LItem.FormID).Contains(LFilter)) then
      begin
        LRow := LCount + C_FIXED_ROWS;
        grdForms.Cells[C_COL_ID, LRow] := IntToStr(LItem.FormID);
        if LItem.SysType = C_SYS_TYPE_REPORT then
          grdForms.Cells[C_COL_KIND, LRow] := TLocalizer.Text('Permissions.KindReport', 'Report')
        else
          grdForms.Cells[C_COL_KIND, LRow] := TLocalizer.Text('Permissions.KindForm', 'Form');
        grdForms.Cells[C_COL_PRODUCT, LRow] := LItem.ProductName;
        grdForms.Cells[C_COL_MODULE, LRow]  := LItem.ModuleName;
        // Ad, ikonuyla birlikte grdFormsDrawCell'de çizilir.
        grdForms.Cells[C_COL_NAME, LRow]    := '';
        if FGrants.TryGetValue(LItem.FormID, LGrant) then
          grdForms.Cells[C_COL_LEVEL, LRow] := LevelName(LGrant.Level)
        else
          grdForms.Cells[C_COL_LEVEL, LRow] := '';
        FRowItems[LCount] := LIndex;
        Inc(LCount);
      end;
    end;
    SetLength(FRowItems, LCount);
    grdForms.RowCount := Max(C_FIXED_ROWS + 1, LCount + C_FIXED_ROWS);
    if LCount = 0 then
      grdForms.Rows[C_FIXED_ROWS].Clear;
  finally
    grdForms.Perform(WM_SETREDRAW, 1, 0);
    grdForms.Invalidate;
  end;
  FillLevelCombo(grdForms.Row);
end;

function TfrmPermissions.RowItem(ARow: Integer; out AItem: TPermissionItem): Boolean;
var
  LIndex: Integer;
begin
  AItem  := Default(TPermissionItem);
  LIndex := ARow - C_FIXED_ROWS;
  Result := (LIndex >= 0) and (LIndex <= High(FRowItems));
  if Result then
    AItem := FItems[FRowItems[LIndex]];
end;

// Seviye kutusu seçili satırın türüne göre dolar (form seviyeleri ya da rapor seviyeleri) ve
// sahibin o satırdaki seviyesi seçili gelir.
procedure TfrmPermissions.FillLevelCombo(ARow: Integer);
var
  LCurrent: Integer;
  LGrant: TPermissionGrant;
  LIndex: Integer;
  LItem: TPermissionItem;
  LLevel: Integer;
begin
  cbxLevel.Items.BeginUpdate;
  try
    cbxLevel.Items.Clear;
    cbxLevel.Items.AddObject(TLocalizer.Text('Permissions.NoAccess', 'No access'), TObject(NativeInt(C_LEVEL_NONE)));
    if RowItem(ARow, LItem) then
    begin
      if LItem.SysType = C_SYS_TYPE_REPORT then
      begin
        for LLevel in C_REPORT_LEVELS do
          cbxLevel.Items.AddObject(LevelName(LLevel), TObject(NativeInt(LLevel)));
      end
      else
      begin
        for LLevel in C_FORM_LEVELS do
          cbxLevel.Items.AddObject(LevelName(LLevel), TObject(NativeInt(LLevel)));
      end;
    end;
  finally
    cbxLevel.Items.EndUpdate;
  end;
  LCurrent := C_LEVEL_NONE;
  if RowItem(ARow, LItem) and FGrants.TryGetValue(LItem.FormID, LGrant) then
    LCurrent := LGrant.Level;
  cbxLevel.ItemIndex := 0;
  for LIndex := 0 to cbxLevel.Items.Count - 1 do
  begin
    if Integer(NativeInt(cbxLevel.Items.Objects[LIndex])) = LCurrent then
      cbxLevel.ItemIndex := LIndex;
  end;
end;

procedure TfrmPermissions.grdFormsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
begin
  FillLevelCombo(ARow);
end;

procedure TfrmPermissions.edtOwnerSearchChange(Sender: TObject);
begin
  FillOwnerList;
end;

procedure TfrmPermissions.edtFormSearchChange(Sender: TObject);
begin
  FillGrid;
end;

procedure TfrmPermissions.chkShowAllClick(Sender: TObject);
begin
  FillGrid;
end;

procedure TfrmPermissions.lstOwnersClick(Sender: TObject);
begin
  if FBusy then
  begin
    // Önceki istek sürüyor; seçim eski satırda kalır.
    lstOwners.ItemIndex := FOwnerIndex;
    Exit;
  end;
  if (lstOwners.ItemIndex < 0) or (lstOwners.ItemIndex = FOwnerIndex) then
    Exit;
  FOwnerIndex := lstOwners.ItemIndex;
  FOwnerID    := Integer(NativeInt(lstOwners.Items.Objects[FOwnerIndex]));
  LoadGrants;
end;

// Seçili sahibin yetki satırlarını yükler.
procedure TfrmPermissions.LoadGrants;
var
  LClient: THVApiClient;
  LFilter: string;
begin
  LClient := TAppContext.Client;
  LFilter := Format('{"Type":%d,"User":%d}', [FGrantType, FOwnerID]);
  RunTask(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_GRANTS, LFilter);
    end,
    procedure(AResult: string)
    begin
      GrantsLoaded(AResult);
    end);
end;

procedure TfrmPermissions.GrantsLoaded(const AJson: string);
var
  LGrant: TPermissionGrant;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LJson: TJSONValue;
begin
  FGrants.Clear;
  LJson := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LJson is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LJson), 'items');
    if LItems is TJSONArray then
    begin
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
        begin
          LItem              := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          LGrant.GrantsID    := TJsonHelper.Int(LItem, 'GrantsID');
          LGrant.ProductID   := TJsonHelper.Int(LItem, 'Product');
          LGrant.ModuleID    := TJsonHelper.Int(LItem, 'Module');
          LGrant.GroupID     := TJsonHelper.Int(LItem, 'Group');
          LGrant.SysType     := TJsonHelper.Int(LItem, 'SysType');
          LGrant.Details     := TJsonHelper.Str(LItem, 'Details');
          LGrant.Level       := TJsonHelper.Int(LItem, 'Grants');
          LGrant.DeleteLevel := TJsonHelper.Int(LItem, 'Delete');
          LGrant.ReportLevel := TJsonHelper.Int(LItem, 'Reports');
          LGrant.Status      := TJsonHelper.Int(LItem, 'Status');
          FGrants.AddOrSetValue(TJsonHelper.Int(LItem, 'Form'), LGrant);
        end;
      end;
    end;
  finally
    LJson.Free;
  end;
  FillGrid;
  lblInfo.Caption := Format(TLocalizer.Text('Permissions.GrantCount', '%d permission(s)'), [FGrants.Count]);
end;

// Kaydedilecek satır. Var olan satırın diğer alanları (Group, Delete, Reports, Details) korunur.
function TfrmPermissions.GrantJson(const AItem: TPermissionItem; ALevel: Integer): string;
var
  LGrant: TPermissionGrant;
  LJson: TJSONObject;
begin
  if not FGrants.TryGetValue(AItem.FormID, LGrant) then
  begin
    LGrant           := Default(TPermissionGrant);
    LGrant.ProductID := AItem.ProductID;
    LGrant.ModuleID  := AItem.ModuleID;
    LGrant.SysType   := AItem.SysType;
  end;
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('Type', TJSONNumber.Create(FGrantType));
    LJson.AddPair('User', TJSONNumber.Create(FOwnerID));
    LJson.AddPair('Product', TJSONNumber.Create(LGrant.ProductID));
    LJson.AddPair('Module', TJSONNumber.Create(LGrant.ModuleID));
    LJson.AddPair('Form', TJSONNumber.Create(AItem.FormID));
    LJson.AddPair('Group', TJSONNumber.Create(LGrant.GroupID));
    LJson.AddPair('SysType', TJSONNumber.Create(LGrant.SysType));
    LJson.AddPair('Details', LGrant.Details);
    LJson.AddPair('Grants', TJSONNumber.Create(ALevel));
    LJson.AddPair('Delete', TJSONNumber.Create(LGrant.DeleteLevel));
    LJson.AddPair('Reports', TJSONNumber.Create(LGrant.ReportLevel));
    LJson.AddPair('Status', TJSONNumber.Create(C_STATUS_ACTIVE));
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

// Seçili satıra kutudaki seviyeyi uygular: satır yoksa ekler, varsa günceller, "No access" ise siler.
// Ardından sahibin yetkileri sunucudan yeniden okunur.
procedure TfrmPermissions.btnApplyClick(Sender: TObject);
var
  LClient: THVApiClient;
  LData: string;
  LExists: Boolean;
  LGrant: TPermissionGrant;
  LGrantsID: Integer;
  LItem: TPermissionItem;
  LLevel: Integer;
begin
  if FBusy or (FOwnerID <= 0) or (cbxLevel.ItemIndex < 0) or not RowItem(grdForms.Row, LItem) then
    Exit;
  LLevel    := Integer(NativeInt(cbxLevel.Items.Objects[cbxLevel.ItemIndex]));
  LExists   := FGrants.TryGetValue(LItem.FormID, LGrant);
  LGrantsID := 0;
  if LExists then
    LGrantsID := LGrant.GrantsID;
  // Değişiklik yoksa sunucuya gidilmez.
  if (not LExists and (LLevel = C_LEVEL_NONE)) or
    (LExists and (LGrant.Level = LLevel) and (LGrant.Status = C_STATUS_ACTIVE)) then
    Exit;
  LClient := TAppContext.Client;
  LData   := GrantJson(LItem, LLevel);
  RunTask(
    function: string
    begin
      if LLevel = C_LEVEL_NONE then
        LClient.EntityDelete(C_ENTITY_GRANTS, LGrantsID)
      else
        LClient.EntitySave(C_ENTITY_GRANTS, LGrantsID, LData);
      Result := '';
    end,
    procedure(AResult: string)
    begin
      LoadGrants;
    end);
end;

procedure TfrmPermissions.btnCloseClick(Sender: TObject);
begin
  Close;
end;

end.
