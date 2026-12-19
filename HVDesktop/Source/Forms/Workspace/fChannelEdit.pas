unit fChannelEdit;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids;

type
  /// Mesajlaşmada seçilebilen bir kullanıcı ([workspace].[GetChatUsersList]).
  TChatUser = record
    UsersID: Integer;
    IconID: Integer;
    Name: string;
  end;

  /// Konuşma açma ve kanal ayrıntısı penceresi (TfrmChat'ten açılır).
  ///   - Chat (View 1), yeni: listeden bir kullanıcı seçilir; OK birebir yazışmayı açar. İki kişi arasında
  ///     yazışma varsa sunucu onun numarasını döndürür.
  ///   - Channels / Announcements (View 2 / 3), yeni ya da var olan: ad, konu ve üyeler (işaretli liste).
  ///     Var olan kanalı yalnızca yöneticisi değiştirir; diğer üyeler pencereyi salt okunur görür. Yönetici,
  ///     ekranın Delete yetkisi de varsa kanalı siler (sunucu Active = 9 yapar, üyelere anlık olay gider).
  /// Kullanıcılar ve kanal sunucudan arka planda okunur; Save kaydı arka planda yazar.
  TfrmChannelEdit = class(TForm)
    lblName: TLabel;
    edtName: TEdit;
    lblTopic: TLabel;
    edtTopic: TEdit;
    lblUsers: TLabel;
    edtSearch: TEdit;
    grdUsers: TDrawGrid;
    lblInfo: TLabel;
    btnSave: TButton;
    btnCancel: TButton;
    btnDelete: TButton;
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormDestroy(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure edtSearchChange(Sender: TObject);
    procedure grdUsersDblClick(Sender: TObject);
    procedure grdUsersDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdUsersKeyPress(Sender: TObject; var Key: Char);
    procedure grdUsersMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X: Integer; Y: Integer);
  strict private
    FBusy: Boolean;
    FCanDelete: Boolean;
    FChannelID: Integer;
    FEditable: Boolean;
    /// Var olan kanalın değiştirilmeyen alanları; kaydederken aynen geri gönderilir.
    FIconID: Integer;
    FIsClosed: Integer;
    FStatus: Integer;
    /// Yöneticiler üyelikten çıkarılamaz (sunucu da çıkarmaz); işaretleri kilitlidir.
    FLocked: TDictionary<Integer, Boolean>;
    FMembers: TDictionary<Integer, Boolean>;
    FResultID: Integer;
    FUsers: TArray<TChatUser>;
    FView: Integer;
    FVisible: TArray<Integer>;
    procedure ApplyFilter;
    function ChatMode: Boolean;
    procedure DataLoaded(const AUsersJson: string; const AItemJson: string; const AError: string);
    function MembersJson: string;
    function ScalePx(AValue: Integer): Integer;
    procedure SetBusy(ABusy: Boolean);
    procedure Setup(AView: Integer; AChannelID: Integer; AFormID: Integer);
    procedure StartLoad;
    procedure ToggleRow(ARow: Integer);
  public
    /// AView: 1 Chat, 2 Channels, 3 Announcements. AChannelID = 0 yeni konuşma. AFormID ekranın formu
    /// (yetki). Kaydedilen / açılan / silinen konuşmanın numarasını döndürür; vazgeçilirse 0.
    class function Execute(AView: Integer; AChannelID: Integer; AFormID: Integer): Integer; static;
  end;

implementation

{$R *.dfm}

uses
  System.JSON,
  System.Math,
  System.Threading,
  uApiClient,
  uAppContext,
  fMessage,
  uAppTheme,
  uIconLibrary,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  uUserGrants;

const
  C_CAP_LOADING      = 23713;  // Loading...
  C_ENTITY_CHANNELS  = 'channels';
  C_ENTITY_USERS     = 'chatusers';
  C_FIELD_ITEMS      = 'items';
  C_FIELD_ITEM       = 'item';
  C_VIEW_CHAT        = 1;
  C_ROLE_ADMIN       = 2;
  C_CAP_USERS        = 10723;   // Users / Kullanıcılar (Chat'te liste başlığı)
  C_CAP_OK           = 10217;   // OK (Chat'te Save yerine)
  C_CAP_NEW          = 10179;   // New (yeni kanal penceresinin başlığı)
  C_ICON_SIZE        = 20;
  C_CELL_PAD         = 8;
  C_CHECK_SIZE       = 16;
  C_STATUS_ACTIVE    = 1;
  C_MESSAGE_CONFIRM_DELETE = 20882;  // silme onayı (fBaseEdit ile aynı)
  C_CONFIRM_FOCUS_NO = 2;

class function TfrmChannelEdit.Execute(AView: Integer; AChannelID: Integer; AFormID: Integer): Integer;
var
  LForm: TfrmChannelEdit;
begin
  LForm := TfrmChannelEdit.Create(Application);
  try
    LForm.Setup(AView, AChannelID, AFormID);
    if LForm.ShowModal = mrOk then
      Result := LForm.FResultID
    else
      Result := 0;
  finally
    LForm.Free;
  end;
end;

procedure TfrmChannelEdit.Setup(AView: Integer; AChannelID: Integer; AFormID: Integer);
begin
  FView      := AView;
  FChannelID := AChannelID;
  FStatus    := C_STATUS_ACTIVE;
  FMembers   := TDictionary<Integer, Boolean>.Create;
  FLocked    := TDictionary<Integer, Boolean>.Create;
  // Yeni konuşma Create yetkisiyle açılır; var olan kanalı yalnızca yönetici değiştirir (yüklenince belli olur).
  FEditable := (FChannelID = 0) and TUserGrants.Can(AFormID, gaCreate);
  // Silme: var olan kanal (Chat değil), ekranın Delete yetkisi; yöneticilik yüklenince eklenir.
  FCanDelete := (FChannelID > 0) and (FView <> C_VIEW_CHAT) and TUserGrants.Can(AFormID, gaDelete);
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
  grdUsers.Color     := C_NAV_COLOR_CARD;
  if FChannelID = 0 then
    Caption := TLocalizer.FormTitle(AFormID, '') + ' - ' + TLocalizer.Caption(C_CAP_NEW, 'New')
  else
    Caption := TLocalizer.FormTitle(AFormID, '');
  if ChatMode then
  begin
    // Birebir yazışma: yalnızca kişi seçilir.
    lblName.Visible  := False;
    edtName.Visible  := False;
    lblTopic.Visible := False;
    edtTopic.Visible := False;
    lblUsers.Caption := TLocalizer.Caption(C_CAP_USERS, 'Users');
    btnSave.Caption  := TLocalizer.Caption(C_CAP_OK, 'OK');
    lblUsers.Top     := edtName.Top;
    edtSearch.Top    := lblUsers.Top + lblUsers.Height + ScalePx(4);
    grdUsers.Top     := edtSearch.Top + edtSearch.Height + ScalePx(8);
    grdUsers.Height  := lblInfo.Top - grdUsers.Top - ScalePx(8);
  end;
  if not TIconLibrary.IsLoaded then
    TIconLibrary.Load;
  grdUsers.DefaultColWidth  := grdUsers.ClientWidth;
  grdUsers.DefaultRowHeight := ScalePx(C_ICON_SIZE + 2 * C_CELL_PAD);
  SetBusy(False);
  StartLoad;
end;

procedure TfrmChannelEdit.FormDestroy(Sender: TObject);
begin
  FMembers.Free;
  FLocked.Free;
end;

procedure TfrmChannelEdit.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  // Yanıt pencereye döneceği için istek sürerken pencere kapatılmaz.
  CanClose := not FBusy;
end;

function TfrmChannelEdit.ChatMode: Boolean;
begin
  Result := (FView = C_VIEW_CHAT) and (FChannelID = 0);
end;

function TfrmChannelEdit.ScalePx(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, 96);
end;

procedure TfrmChannelEdit.SetBusy(ABusy: Boolean);
begin
  FBusy             := ABusy;
  btnSave.Visible   := FEditable;
  btnSave.Enabled   := not ABusy;
  btnDelete.Visible := FCanDelete and FEditable;
  btnDelete.Enabled := not ABusy;
  btnCancel.Enabled := not ABusy;
  edtName.ReadOnly  := not FEditable;
  edtTopic.ReadOnly := not FEditable;
  if ABusy then
    lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
end;

// Kullanıcılar (ve var olan kanalda kanalın kendisi) arka planda okunur.
procedure TfrmChannelEdit.StartLoad;
var
  LChannelID: Integer;
  LClient: THVApiClient;
  LLanguage: string;
  LSelf: TfrmChannelEdit;
  LView: Integer;
begin
  LClient    := TAppContext.Client;
  LChannelID := FChannelID;
  LView      := FView;
  LLanguage  := TLocalizer.Language;
  LSelf      := Self;
  SetBusy(True);
  TTask.Run(
    procedure
    var
      LError: string;
      LItem: string;
      LUsers: string;
    begin
      LError := '';
      LItem  := '';
      LUsers := '';
      try
        LUsers := LClient.EntityList(C_ENTITY_USERS, Format('{"View":%d}', [LView]));
        if LChannelID > 0 then
          LItem := LClient.EntityItem(C_ENTITY_CHANNELS, LChannelID, LLanguage);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.DataLoaded(LUsers, LItem, LError);
        end);
    end);
end;

procedure TfrmChannelEdit.DataLoaded(const AUsersJson: string; const AItemJson: string; const AError: string);
var
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LMember: TJSONObject;
  LMembers: TJSONValue;
  LRow: TJSONObject;
  LUser: TChatUser;
begin
  SetBusy(False);
  lblInfo.Caption := AError;
  if AError = '' then
  begin
    FUsers := nil;
    LJson  := TJSONObject.ParseJSONValue(AUsersJson);
    try
      LItems := nil;
      if LJson is TJSONObject then
        LItems := TJsonHelper.Find(TJSONObject(LJson), C_FIELD_ITEMS);
      if LItems is TJSONArray then
      begin
        for LIndex := 0 to TJSONArray(LItems).Count - 1 do
        begin
          if TJSONArray(LItems).Items[LIndex] is TJSONObject then
          begin
            LRow := TJSONObject(TJSONArray(LItems).Items[LIndex]);
            LUser.UsersID := TJsonHelper.Int(LRow, 'UsersID');
            LUser.IconID  := TJsonHelper.Int(LRow, 'IconID');
            LUser.Name    := TJsonHelper.Str(LRow, 'FullName');
            FUsers := FUsers + [LUser];
          end;
        end;
      end;
    finally
      LJson.Free;
    end;
    if AItemJson <> '' then
    begin
      LJson := TJSONObject.ParseJSONValue(AItemJson);
      try
        LItem := nil;
        if LJson is TJSONObject then
        begin
          LItem := TJSONObject(LJson);
          // Tek kayıt {"item": {...}} içinde gelir (bkz. TfrmEntityEdit).
          if TJsonHelper.Find(LItem, C_FIELD_ITEM) is TJSONObject then
            LItem := TJSONObject(TJsonHelper.Find(LItem, C_FIELD_ITEM));
        end;
        if LItem <> nil then
        begin
          edtName.Text  := TJsonHelper.Str(LItem, 'ChannelName');
          edtTopic.Text := TJsonHelper.Str(LItem, 'Topic');
          FEditable     := TJsonHelper.Int(LItem, 'MyRole') = C_ROLE_ADMIN;
          FStatus       := TJsonHelper.Int(LItem, 'Status', C_STATUS_ACTIVE);
          FIconID       := TJsonHelper.Int(LItem, 'IconID');
          FIsClosed     := IfThen(TJsonHelper.Bool(LItem, 'IsClosed'), 1, 0);
          LMembers      := TJSONObject.ParseJSONValue(TJsonHelper.Str(LItem, 'MembersJson'));
          try
            if LMembers is TJSONArray then
            begin
              for LIndex := 0 to TJSONArray(LMembers).Count - 1 do
              begin
                if TJSONArray(LMembers).Items[LIndex] is TJSONObject then
                begin
                  LMember := TJSONObject(TJSONArray(LMembers).Items[LIndex]);
                  FMembers.AddOrSetValue(TJsonHelper.Int(LMember, 'UsersID'), True);
                  if TJsonHelper.Int(LMember, 'Role') = C_ROLE_ADMIN then
                    FLocked.AddOrSetValue(TJsonHelper.Int(LMember, 'UsersID'), True);
                end;
              end;
            end;
          finally
            LMembers.Free;
          end;
        end;
      finally
        LJson.Free;
      end;
      SetBusy(False);
    end;
  end;
  ApplyFilter;
  if edtName.Visible and edtName.CanFocus then
    edtName.SetFocus
  else if edtSearch.CanFocus then
    edtSearch.SetFocus;
end;

// Arama süzgeci; kanal modunda üyeler en üstte.
procedure TfrmChannelEdit.ApplyFilter;
var
  LFilter: string;
  LIndex: Integer;
  LMembers: TArray<Integer>;
  LOthers: TArray<Integer>;
begin
  LFilter  := AnsiLowerCase(Trim(edtSearch.Text));
  LMembers := nil;
  LOthers  := nil;
  for LIndex := 0 to High(FUsers) do
  begin
    if (LFilter = '') or AnsiLowerCase(FUsers[LIndex].Name).Contains(LFilter) then
    begin
      if not ChatMode and FMembers.ContainsKey(FUsers[LIndex].UsersID) then
        LMembers := LMembers + [LIndex]
      else
        LOthers := LOthers + [LIndex];
    end;
  end;
  FVisible := LMembers + LOthers;
  grdUsers.RowCount := Max(1, Length(FVisible));
  grdUsers.Invalidate;
end;

procedure TfrmChannelEdit.edtSearchChange(Sender: TObject);
begin
  ApplyFilter;
end;

procedure TfrmChannelEdit.ToggleRow(ARow: Integer);
var
  LUsersID: Integer;
begin
  if ChatMode or not FEditable or FBusy or (ARow < 0) or (ARow > High(FVisible)) then
    Exit;
  LUsersID := FUsers[FVisible[ARow]].UsersID;
  if FMembers.ContainsKey(LUsersID) then
  begin
    if not FLocked.ContainsKey(LUsersID) then
      FMembers.Remove(LUsersID);
  end
  else
    FMembers.Add(LUsersID, True);
  grdUsers.Invalidate;
end;

// Kanal modunda satıra tıklamak işareti değiştirir; Chat'te satır seçilir.
procedure TfrmChannelEdit.grdUsersMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X: Integer; Y: Integer);
var
  LCol: Integer;
  LRow: Integer;
begin
  if Button <> mbLeft then
    Exit;
  grdUsers.MouseToCell(X, Y, LCol, LRow);
  ToggleRow(LRow);
end;

procedure TfrmChannelEdit.grdUsersKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = ' ' then
  begin
    Key := #0;
    ToggleRow(grdUsers.Row);
  end;
end;

// Chat'te çift tıklama seçimi onaylar.
procedure TfrmChannelEdit.grdUsersDblClick(Sender: TObject);
begin
  if ChatMode and btnSave.Enabled then
    btnSaveClick(btnSave);
end;

procedure TfrmChannelEdit.grdUsersDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LBox: TRect;
  LCanvas: TCanvas;
  LFlags: Cardinal;
  LIcon: TRect;
  LLeft: Integer;
  LText: TRect;
  LUser: TChatUser;
begin
  LCanvas := grdUsers.Canvas;
  LCanvas.Font.Assign(grdUsers.Font);
  LCanvas.Brush.Style := bsSolid;
  if (gdSelected in AState) and (ARow <= High(FVisible)) then
    LCanvas.Brush.Color := C_NAV_COLOR_SELECTED
  else
    LCanvas.Brush.Color := C_NAV_COLOR_CARD;
  LCanvas.FillRect(ARect);
  if (ARow >= 0) and (ARow <= High(FVisible)) then
  begin
    LUser := FUsers[FVisible[ARow]];
    LLeft := ARect.Left + ScalePx(C_CELL_PAD);
    if not ChatMode then
    begin
      LBox := Rect(0, 0, ScalePx(C_CHECK_SIZE), ScalePx(C_CHECK_SIZE));
      LBox.Offset(LLeft, ARect.Top + (ARect.Height - LBox.Height) div 2);
      LFlags := DFCS_BUTTONCHECK or DFCS_FLAT;
      if FMembers.ContainsKey(LUser.UsersID) then
        LFlags := LFlags or DFCS_CHECKED;
      if FLocked.ContainsKey(LUser.UsersID) or not FEditable then
        LFlags := LFlags or DFCS_INACTIVE;
      DrawFrameControl(LCanvas.Handle, LBox, DFC_BUTTON, LFlags);
      LLeft := LBox.Right + ScalePx(C_CELL_PAD);
    end;
    LIcon := Rect(0, 0, ScalePx(C_ICON_SIZE), ScalePx(C_ICON_SIZE));
    LIcon.Offset(LLeft, ARect.Top + (ARect.Height - LIcon.Height) div 2);
    LCanvas.Brush.Style := bsClear;
    if TIconLibrary.IsLoaded and (LUser.IconID > 0) and (LUser.IconID < TIconLibrary.Count) then
      TIconLibrary.Collection.Draw(LCanvas, LIcon, LUser.IconID, True);
    LText := Rect(LIcon.Right + ScalePx(C_CELL_PAD), ARect.Top, ARect.Right - ScalePx(C_CELL_PAD), ARect.Bottom);
    LCanvas.Font.Color := C_NAV_COLOR_TEXT;
    DrawText(LCanvas.Handle, PChar(LUser.Name), Length(LUser.Name), LText,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  end;
end;

function TfrmChannelEdit.MembersJson: string;
var
  LArray: TJSONArray;
  LUsersID: Integer;
begin
  LArray := TJSONArray.Create;
  try
    for LUsersID in FMembers.Keys do
      LArray.Add(LUsersID);
    Result := LArray.ToJSON;
  finally
    LArray.Free;
  end;
end;

// Kanal silinir (onaydan sonra). Sunucu yönetici ve Delete yetkisini yeniden denetler.
procedure TfrmChannelEdit.btnDeleteClick(Sender: TObject);
var
  LChannelID: Integer;
  LClient: THVApiClient;
  LSelf: TfrmChannelEdit;
begin
  if FBusy or not FEditable or not FCanDelete then
    Exit;
  if not TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?')) then
    Exit;
  LClient    := TAppContext.Client;
  LChannelID := FChannelID;
  LSelf      := Self;
  SetBusy(True);
  TTask.Run(
    procedure
    var
      LError: string;
    begin
      LError := '';
      try
        LClient.EntityDelete(C_ENTITY_CHANNELS, LChannelID);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.SetBusy(False);
          LSelf.lblInfo.Caption := LError;
          if LError = '' then
          begin
            LSelf.FResultID   := LChannelID;
            LSelf.ModalResult := mrOk;
          end;
        end);
    end);
end;

// Chat: seçili kullanıcıyla yazışma açılır. Kanal: ad zorunlu; ad, konu ve üyeler yazılır.
procedure TfrmChannelEdit.btnSaveClick(Sender: TObject);
var
  LChannelID: Integer;
  LClient: THVApiClient;
  LData: string;
  LJson: TJSONObject;
  LSelf: TfrmChannelEdit;
  LValid: Boolean;
begin
  if FBusy or not FEditable then
    Exit;
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('View', TJSONNumber.Create(FView));
    if ChatMode then
    begin
      LValid := (grdUsers.Row >= 0) and (grdUsers.Row <= High(FVisible));
      if LValid then
        LJson.AddPair('PeerUserID', TJSONNumber.Create(FUsers[FVisible[grdUsers.Row]].UsersID));
    end
    else
    begin
      LValid := Trim(edtName.Text) <> '';
      LJson.AddPair('ChannelName', Trim(edtName.Text));
      LJson.AddPair('Topic', Trim(edtTopic.Text));
      LJson.AddPair('IsClosed', TJSONNumber.Create(FIsClosed));
      LJson.AddPair('Status', TJSONNumber.Create(FStatus));
      LJson.AddPair('IconID', TJSONNumber.Create(FIconID));
      LJson.AddPair('MembersJson', MembersJson);
    end;
    LData := LJson.ToJSON;
  finally
    LJson.Free;
  end;
  if not LValid then
  begin
    if edtName.Visible and edtName.CanFocus then
      edtName.SetFocus
    else if grdUsers.CanFocus then
      grdUsers.SetFocus;
  end
  else
  begin
    LClient    := TAppContext.Client;
    LChannelID := FChannelID;
    LSelf      := Self;
    SetBusy(True);
    TTask.Run(
      procedure
      var
        LError: string;
        LID: Integer;
      begin
        LError := '';
        LID    := 0;
        try
          LID := LClient.EntitySave(C_ENTITY_CHANNELS, LChannelID, LData);
        except
          on E: Exception do
            LError := E.Message;
        end;
        TThread.Queue(nil,
          procedure
          begin
            LSelf.SetBusy(False);
            LSelf.lblInfo.Caption := LError;
            if LError = '' then
            begin
              LSelf.FResultID   := LID;
              LSelf.ModalResult := mrOk;
            end;
          end);
      end);
  end;
end;

end.
