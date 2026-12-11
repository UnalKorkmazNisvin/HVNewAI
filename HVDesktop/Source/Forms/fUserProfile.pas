unit fUserProfile;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  uApiClient;

type
  /// Oturum açan kullanıcının kendi profil bilgileri ([system].[GetMyProfile], entity "myprofile").
  TUserProfileData = record
    FullName: string;
    LoginName: string;
    /// [system].[Geographics] Languages (1118) kaydı: LanguageID = GeographicID, LanguageCode = GeographicCode.
    LanguageID: Integer;
    LanguageCode: string;
    /// İkon kütüphanesindeki sıra; 0 = ikon yok.
    IconID: Integer;
    /// Profili sunucudan okur; okunamazsa hata fırlatır.
    class function Load(AClient: THVApiClient): TUserProfileData; static;
  end;

  /// Profil formunun sonucu (form nasıl kapatılırsa kapatılsın, yapılmış kayıtları bildirir).
  TUserProfileResult = record
    /// Dil ya da ikon kaydedildi.
    Saved: Boolean;
    LanguageChanged: Boolean;
    /// Parola değişti: sunucu kullanıcının tüm oturumlarını kapattı, yeniden giriş gerekir.
    PasswordChanged: Boolean;
    IconID: Integer;
  end;

  /// Kullanıcının kendi profil formu: dilini, ikonunu ve parolasını değiştirir. Üst şeritteki kullanıcı
  /// alanından açılır. Yetki istemez; sunucu kaydı her zaman oturumdaki kullanıcıdan bulur.
  ///   LResult := TfrmUserProfile.Execute(FClient);
  /// Dil ve ikon "myprofile" kaydıyla, parola auth/change-password ile kaydedilir. Parola alanları boş
  /// bırakılırsa parola değişmez.
  TfrmUserProfile = class(TForm)
    pbAvatar: TPaintBox;
    lblFullName: TLabel;
    lblLoginName: TLabel;
    lblLanguage: TLabel;
    cbxLanguage: TComboBox;
    lblIcon: TLabel;
    edtIconSearch: TEdit;
    grdIcons: TDrawGrid;
    lblIconName: TLabel;
    btnNoIcon: TButton;
    lblPassword: TLabel;
    edtCurrentPassword: TEdit;
    edtNewPassword: TEdit;
    edtConfirmPassword: TEdit;
    btnSave: TButton;
    btnClose: TButton;
    procedure pbAvatarPaint(Sender: TObject);
    procedure edtIconSearchChange(Sender: TObject);
    procedure grdIconsClick(Sender: TObject);
    procedure grdIconsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdIconsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
    procedure btnNoIconClick(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
  strict private
    FClient: THVApiClient;
    /// True: ikon listesi kodla dolduruluyor; grid'in seçim olayları ikon seçimi sayılmaz.
    FFilling: Boolean;
    FIconID: Integer;
    /// Listede görünen ikonların kütüphanedeki sıraları (arama süzgecinden sonra).
    FIconIndexes: TArray<Integer>;
    /// cbxLanguage satırlarının dil kayıtları (GeographicID) ve kodları (GeographicCode).
    FLanguageIDs: TArray<Integer>;
    FLanguageCodes: TArray<string>;
    /// Dil kayıtlarının [TransferOrder] değerleri; liste bu sıradadır.
    FLanguageOrders: TArray<Integer>;
    FOriginal: TUserProfileData;
    FResult: TUserProfileResult;
    procedure AddLanguage(AID: Integer; const ACode: string; const AName: string; AOrder: Integer);
    procedure ApplyIconFilter;
    function IconAt(ACol: Integer; ARow: Integer; out AIconID: Integer): Boolean;
    procedure LoadLanguages;
    procedure SavePassword;
    procedure SaveProfile;
    procedure SelectLanguage(AID: Integer; const ACode: string);
    procedure SetIcon(AIconID: Integer);
    procedure Setup(AClient: THVApiClient);
    function ValidatePassword: Boolean;
  public
    /// Profili sunucudan okur ve formu açar. Profil okunamazsa hata mesajı gösterir, form açılmaz.
    class function Execute(AClient: THVApiClient): TUserProfileResult; static;
  end;

implementation

{$R *.dfm}

uses
  System.Math,
  System.Generics.Collections,
  System.JSON,
  System.UITypes,
  uAppTheme,
  uCaptionIds,
  uClientLog,
  uIconLibrary,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  fMessage;

const
  C_ENTITY_MY_PROFILE  = 'myprofile';
  C_ENTITY_GEOGRAPHICS = 'geographics';
  C_TYPE_LANGUAGES     = 1118;  // [system].[Geographics]: Languages
  C_LEVEL_ALLOWED      = 1;     // dil kaydında [Level] = 1: sistemde kullanımına izin verilen dil
  C_FIRST_ICON         = 1;     // 0 "ikon yok" demektir; listede gösterilmez
  C_ICON_DRAW_SIZE     = 28;    // 96 DPI
  C_CELL_INSET         = 2;
  C_CELL_RADIUS        = 8;
  C_AVATAR_GLYPH_SIZE  = 28;
  C_BASE_PPI           = 96;

  // Caption ve mesaj kayıtları. Bileşenlerin metinleri DFM'deki Tag değerlerinden gelir (TLocalizer.Apply).
  C_CAP_NO_ICON               = 23669;  // No Icon
  C_MESSAGE_PASSWORD_REQUIRED = 21017;  // * Password * field must have a value...
  C_MESSAGE_PASSWORD_MISMATCH = 21048;  // Password confirmation is not valid...
  C_MESSAGE_LOAD_FAILED       = 23670;  // The profile could not be loaded.
  C_MESSAGE_SAVE_FAILED       = 23671;  // The profile could not be saved.
  C_MESSAGE_PASSWORD_CHANGED  = 23672;  // Your password was changed. (ipucu: yeniden giriş yapın)

  C_TEXT_LOAD_FAILED      = 'The profile could not be loaded.';
  C_TEXT_SAVE_FAILED      = 'The profile could not be saved.';
  C_TEXT_NO_ICON          = 'No icon';
  C_TEXT_PASSWORD_FIELDS  = 'To change the password, fill in the current password and the new password twice.';
  C_TEXT_PASSWORD_MISMATCH = 'The new password and its confirmation are not the same.';
  C_TEXT_PASSWORD_CHANGED = 'Your password was changed.';
  C_TEXT_SIGN_IN_AGAIN    = 'All your sessions were closed. Please sign in again with the new password.';

{ TUserProfileData }

class function TUserProfileData.Load(AClient: THVApiClient): TUserProfileData;
var
  LItem: TJSONValue;
  LJson: TJSONValue;
begin
  Result := Default(TUserProfileData);
  LJson  := TJSONObject.ParseJSONValue(
    AClient.EntityItem(C_ENTITY_MY_PROFILE, AClient.Session.UsersID, TLocalizer.Language));
  try
    LItem := nil;
    if LJson is TJSONObject then
      LItem := TJsonHelper.Find(TJSONObject(LJson), 'item');
    if not (LItem is TJSONObject) then
      raise EApiError.Create(0, TLocalizer.Text('Api.BadResponse', 'Unexpected response from the server'));
    Result.FullName     := TJsonHelper.Str(TJSONObject(LItem), 'FullName');
    Result.LoginName    := TJsonHelper.Str(TJSONObject(LItem), 'LoginName');
    Result.LanguageID   := TJsonHelper.Int(TJSONObject(LItem), 'LanguageID');
    Result.LanguageCode := UpperCase(Trim(TJsonHelper.Str(TJSONObject(LItem), 'LanguageCode')));
    Result.IconID       := TJsonHelper.Int(TJSONObject(LItem), 'IconID');
  finally
    LJson.Free;
  end;
end;

{ TfrmUserProfile }

class function TfrmUserProfile.Execute(AClient: THVApiClient): TUserProfileResult;
var
  LError: string;
  LForm: TfrmUserProfile;
  LLoaded: Boolean;
begin
  Result := Default(TUserProfileResult);
  LForm  := TfrmUserProfile.Create(nil);
  try
    LLoaded       := False;
    Screen.Cursor := crHourGlass;
    try
      try
        LForm.Setup(AClient);
        LLoaded := True;
      except
        on E: Exception do
          LError := E.Message;
      end;
    finally
      Screen.Cursor := crDefault;
    end;
    if LLoaded then
    begin
      LForm.ShowModal;
      Result := LForm.FResult;
    end
    else
      // İpucu satırında sunucunun bildirdiği neden gösterilir.
      TfrmMessage.Execute(C_MESSAGE_LOAD_FAILED, 1, TLocalizer.Message(C_MESSAGE_LOAD_FAILED, C_TEXT_LOAD_FAILED),
        LError);
  finally
    LForm.Free;
  end;
end;

procedure TfrmUserProfile.Setup(AClient: THVApiClient);
begin
  FClient := AClient;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  // Formun Tag değeri FormID'dir (bu formun form kaydı yok); başlık caption kaydından alınır.
  Caption        := TLocalizer.Caption(C_CAP_MY_PROFILE, Caption);
  FOriginal      := TUserProfileData.Load(AClient);
  FResult.IconID := FOriginal.IconID;
  lblFullName.Caption     := FOriginal.FullName;
  lblLoginName.Caption    := FOriginal.LoginName;
  lblLoginName.Font.Color := C_COLOR_TEXT_SECONDARY;
  lblIconName.Font.Color  := C_COLOR_TEXT_SECONDARY;
  LoadLanguages;
  SelectLanguage(FOriginal.LanguageID, FOriginal.LanguageCode);
  try
    TIconLibrary.Load;
  except
    // İkon paketi yüklenemezse form ikon listesi boş olarak açılır; dil ve parola yine değiştirilebilir.
    on E: Exception do
      TClientLog.Error('Icon pack could not be loaded: ' + E.Message);
  end;
  ApplyIconFilter;
  SetIcon(FOriginal.IconID);
end;

procedure TfrmUserProfile.AddLanguage(AID: Integer; const ACode: string; const AName: string; AOrder: Integer);
var
  LCode: string;
  LIndex: Integer;
  LPos: Integer;
  LText: string;
begin
  LCode := UpperCase(Trim(ACode));
  // Users.LanguageCode 3 karakterdir: kodu boş ya da daha uzun olan dil kaydı seçeneklere alınmaz.
  if (AID > 0) and (Length(LCode) in [2, 3]) then
  begin
    // Sıra dil kaydının [TransferOrder] değeridir: kayıt, sırası kendisinden büyük olan ilk kaydın önüne girer.
    LPos := Length(FLanguageOrders);
    for LIndex := High(FLanguageOrders) downto 0 do
    begin
      if FLanguageOrders[LIndex] > AOrder then
        LPos := LIndex;
    end;
    if (AName = '') or SameText(AName, LCode) then
      LText := LCode
    else
      LText := Format('%s (%s)', [AName, LCode]);
    Insert(AID, FLanguageIDs, LPos);
    Insert(LCode, FLanguageCodes, LPos);
    Insert(AOrder, FLanguageOrders, LPos);
    cbxLanguage.Items.Insert(LPos, LText);
  end;
end;

// Dil seçenekleri: [system].[Geographics] Languages (1118) kayıtlarından sistemde kullanımına izin
// verilenler ([Level] = 1; sunucu da aynı koşulu denetler). Kullanıcıya LanguageID =
// GeographicID ve LanguageCode = GeographicCode yazılır. Liste sunucudan alınamazsa seçenek yoktur;
// dil değiştirilemez, ikon ve parola yine değiştirilebilir.
procedure TfrmUserProfile.LoadLanguages;
var
  LFilter: TJSONObject;
  LItem: TJSONValue;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LName: string;
  LText: string;
begin
  cbxLanguage.Items.Clear;
  FLanguageIDs    := nil;
  FLanguageCodes  := nil;
  FLanguageOrders := nil;
  try
    LFilter := TJSONObject.Create;
    try
      LFilter.AddPair('GeographicType', TJSONNumber.Create(C_TYPE_LANGUAGES));
      LFilter.AddPair('Language', TLocalizer.Language);
      LText := LFilter.ToJSON;
    finally
      LFilter.Free;
    end;
    LJson := TJSONObject.ParseJSONValue(FClient.EntityList(C_ENTITY_GEOGRAPHICS, LText));
    try
      LItems := nil;
      if LJson is TJSONObject then
        LItems := TJsonHelper.Find(TJSONObject(LJson), 'items');
      if LItems is TJSONArray then
      begin
        for LItem in TJSONArray(LItems) do
        begin
          if (LItem is TJSONObject) and (TJsonHelper.Int(TJSONObject(LItem), 'Level') = C_LEVEL_ALLOWED) then
          begin
            LName := TJsonHelper.Str(TJSONObject(LItem), 'NameUser');
            if LName = '' then
              LName := TJsonHelper.Str(TJSONObject(LItem), 'NameEN');
            AddLanguage(TJsonHelper.Int(TJSONObject(LItem), 'GeographicID'),
              TJsonHelper.Str(TJSONObject(LItem), 'GeographicCode'), LName,
              TJsonHelper.Int(TJSONObject(LItem), 'TransferOrder'));
          end;
        end;
      end;
    finally
      LJson.Free;
    end;
  except
    on E: Exception do
      TClientLog.Error('Language list could not be loaded: ' + E.Message);
  end;
end;

// Kullanıcının dili önce LanguageID ile, kaydı bulunamazsa LanguageCode ile aranır (eski kayıtlarda
// yalnızca kod dolu olabilir). İkisi de listede yoksa seçim boş kalır.
procedure TfrmUserProfile.SelectLanguage(AID: Integer; const ACode: string);
var
  LCode: string;
  LIndex: Integer;
  LSelected: Integer;
begin
  LCode     := UpperCase(Trim(ACode));
  LSelected := -1;
  for LIndex := 0 to High(FLanguageIDs) do
  begin
    if (LSelected < 0) and (AID > 0) and (FLanguageIDs[LIndex] = AID) then
      LSelected := LIndex;
  end;
  for LIndex := 0 to High(FLanguageCodes) do
  begin
    if (LSelected < 0) and (LCode <> '') and (FLanguageCodes[LIndex] = LCode) then
      LSelected := LIndex;
  end;
  cbxLanguage.ItemIndex := LSelected;
end;

// İkon listesi: adı arama metnini içeren ikonlar. Sütun sayısı grid'in genişliğine göre belirlenir.
procedure TfrmUserProfile.ApplyIconFilter;
var
  LCols: Integer;
  LCount: Integer;
  LFilter: string;
  LIndex: Integer;
begin
  FIconIndexes := nil;
  if TIconLibrary.IsLoaded then
  begin
    LFilter := LowerCase(Trim(string(edtIconSearch.Text)));
    LCount  := 0;
    SetLength(FIconIndexes, TIconLibrary.Count);
    for LIndex := C_FIRST_ICON to TIconLibrary.Count - 1 do
    begin
      if (LFilter = '') or LowerCase(TIconLibrary.NameOf(LIndex)).Contains(LFilter) then
      begin
        FIconIndexes[LCount] := LIndex;
        Inc(LCount);
      end;
    end;
    SetLength(FIconIndexes, LCount);
  end;
  FFilling := True;
  try
    LCols             := Max(1, grdIcons.ClientWidth div Max(1, grdIcons.DefaultColWidth));
    grdIcons.ColCount := LCols;
    grdIcons.RowCount := Max(1, (Length(FIconIndexes) + LCols - 1) div LCols);
  finally
    FFilling := False;
  end;
  grdIcons.Invalidate;
end;

function TfrmUserProfile.IconAt(ACol: Integer; ARow: Integer; out AIconID: Integer): Boolean;
var
  LPosition: Integer;
begin
  LPosition := ARow * grdIcons.ColCount + ACol;
  Result    := (LPosition >= 0) and (LPosition < Length(FIconIndexes));
  if Result then
    AIconID := FIconIndexes[LPosition]
  else
    AIconID := 0;
end;

procedure TfrmUserProfile.SetIcon(AIconID: Integer);
begin
  FIconID := AIconID;
  if TIconLibrary.IsLoaded and (FIconID > 0) and (FIconID < TIconLibrary.Count) then
    lblIconName.Caption := TIconLibrary.NameOf(FIconID)
  else
    lblIconName.Caption := TLocalizer.Caption(C_CAP_NO_ICON, C_TEXT_NO_ICON);
  pbAvatar.Invalidate;
  grdIcons.Invalidate;
end;

procedure TfrmUserProfile.edtIconSearchChange(Sender: TObject);
begin
  ApplyIconFilter;
end;

// Fareyle tıklanan hücre (o anda seçili olan hücre de olabilir; onda OnSelectCell tetiklenmez).
procedure TfrmUserProfile.grdIconsClick(Sender: TObject);
var
  LIconID: Integer;
begin
  if not FFilling and IconAt(grdIcons.Col, grdIcons.Row, LIconID) then
    SetIcon(LIconID);
end;

// Klavyeyle gezinirken seçilen hücre.
procedure TfrmUserProfile.grdIconsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
var
  LIconID: Integer;
begin
  CanSelect := IconAt(ACol, ARow, LIconID);
  if CanSelect and not FFilling then
    SetIcon(LIconID);
end;

procedure TfrmUserProfile.grdIconsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LCell: TRect;
  LIcon: TRect;
  LIconID: Integer;
  LSize: Integer;
begin
  grdIcons.Canvas.Brush.Style := bsSolid;
  grdIcons.Canvas.Brush.Color := C_NAV_COLOR_CARD;
  grdIcons.Canvas.FillRect(ARect);
  if TIconLibrary.IsLoaded and IconAt(ACol, ARow, LIconID) then
  begin
    if LIconID = FIconID then
    begin
      // Seçili ikon: vurgu renginde çerçeveli dolgu.
      LCell := ARect;
      LCell.Inflate(-C_CELL_INSET, -C_CELL_INSET);
      grdIcons.Canvas.Brush.Color := C_NAV_COLOR_SELECTED;
      grdIcons.Canvas.Pen.Color   := C_NAV_COLOR_ACCENT;
      grdIcons.Canvas.RoundRect(LCell.Left, LCell.Top, LCell.Right, LCell.Bottom, C_CELL_RADIUS, C_CELL_RADIUS);
    end;
    LSize := MulDiv(C_ICON_DRAW_SIZE, CurrentPPI, C_BASE_PPI);
    LIcon := Rect(0, 0, LSize, LSize);
    LIcon.Offset(ARect.Left + (ARect.Width - LSize) div 2, ARect.Top + (ARect.Height - LSize) div 2);
    TIconLibrary.Collection.Draw(grdIcons.Canvas, LIcon, LIconID, True);
  end;
end;

procedure TfrmUserProfile.btnNoIconClick(Sender: TObject);
begin
  SetIcon(0);
end;

// Seçili ikon; ikon yoksa kişi simgesi.
procedure TfrmUserProfile.pbAvatarPaint(Sender: TObject);
var
  LGlyph: string;
  LRect: TRect;
begin
  LRect := pbAvatar.ClientRect;
  if TIconLibrary.IsLoaded and (FIconID > 0) and (FIconID < TIconLibrary.Count) then
    TIconLibrary.Collection.Draw(pbAvatar.Canvas, LRect, FIconID, True)
  else
  begin
    LGlyph := C_GLYPH_CONTACT;
    pbAvatar.Canvas.Brush.Style := bsClear;
    pbAvatar.Canvas.Font.Name   := TNavPane.IconFontName;
    pbAvatar.Canvas.Font.Height := -MulDiv(C_AVATAR_GLYPH_SIZE, CurrentPPI, C_BASE_PPI);
    pbAvatar.Canvas.Font.Color  := C_NAV_COLOR_SUBTLE;
    DrawText(pbAvatar.Canvas.Handle, PChar(LGlyph), Length(LGlyph), LRect,
      DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
  end;
end;

// Parola değişecekse üç alan da dolu olmalı ve yeni parola iki kez aynı yazılmalıdır. Uzunluk kuralını
// sunucu denetler (ayarlardaki en kısa parola uzunluğu).
function TfrmUserProfile.ValidatePassword: Boolean;
begin
  Result := False;
  if (edtCurrentPassword.Text = '') or (edtNewPassword.Text = '') or (edtConfirmPassword.Text = '') then
  begin
    TfrmMessage.Execute(C_MESSAGE_PASSWORD_REQUIRED, 1,
      TLocalizer.Message(C_MESSAGE_PASSWORD_REQUIRED, C_TEXT_PASSWORD_FIELDS));
    edtCurrentPassword.SetFocus;
  end
  else if edtNewPassword.Text <> edtConfirmPassword.Text then
  begin
    TfrmMessage.Execute(C_MESSAGE_PASSWORD_MISMATCH, 1,
      TLocalizer.Message(C_MESSAGE_PASSWORD_MISMATCH, C_TEXT_PASSWORD_MISMATCH));
    edtConfirmPassword.SetFocus;
  end
  else
    Result := True;
end;

// Dil ya da ikon değiştiyse kaydeder. Dil değiştiyse oturumdaki dil kodu da güncellenir; ana form
// caption setini yeni dille yeniden yükler.
procedure TfrmUserProfile.SaveProfile;
var
  LCode: string;
  LData: TJSONObject;
  LLanguageID: Integer;
  LText: string;
begin
  // Dil seçilmemişse (liste alınamadı ya da kullanıcının dili listede yok) kayıttaki dil korunur.
  LLanguageID := FOriginal.LanguageID;
  LCode       := FOriginal.LanguageCode;
  if (cbxLanguage.ItemIndex >= 0) and (cbxLanguage.ItemIndex <= High(FLanguageIDs)) then
  begin
    LLanguageID := FLanguageIDs[cbxLanguage.ItemIndex];
    LCode       := FLanguageCodes[cbxLanguage.ItemIndex];
  end;
  if (LLanguageID <> FOriginal.LanguageID) or (LCode <> FOriginal.LanguageCode) or (FIconID <> FOriginal.IconID) then
  begin
    LData := TJSONObject.Create;
    try
      LData.AddPair('LanguageID', TJSONNumber.Create(LLanguageID));
      LData.AddPair('IconID', TJSONNumber.Create(FIconID));
      LText := LData.ToJSON;
    finally
      LData.Free;
    end;
    FClient.EntitySave(C_ENTITY_MY_PROFILE, FClient.Session.UsersID, LText);
    FResult.Saved  := True;
    FResult.IconID := FIconID;
    if LCode <> FOriginal.LanguageCode then
    begin
      FResult.LanguageChanged := True;
      FClient.SetSessionLanguage(LCode);
    end;
    // Parola kaydı başarısız olur da form açık kalırsa aynı değerler yeniden kaydedilmez.
    FOriginal.LanguageID   := LLanguageID;
    FOriginal.LanguageCode := LCode;
    FOriginal.IconID       := FIconID;
  end;
end;

procedure TfrmUserProfile.SavePassword;
begin
  FClient.ChangePassword(string(edtCurrentPassword.Text), string(edtNewPassword.Text));
  FResult.PasswordChanged := True;
end;

procedure TfrmUserProfile.btnSaveClick(Sender: TObject);
var
  LError: string;
  LHasPassword: Boolean;
  LHint: string;
begin
  LHasPassword := (edtCurrentPassword.Text <> '') or (edtNewPassword.Text <> '') or (edtConfirmPassword.Text <> '');
  if LHasPassword and not ValidatePassword then
    Exit;
  LError        := '';
  Screen.Cursor := crHourGlass;
  try
    try
      SaveProfile;
      if LHasPassword then
        SavePassword;
    except
      on E: Exception do
        LError := E.Message;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  if LError <> '' then
    TfrmMessage.Execute(C_MESSAGE_SAVE_FAILED, 1, TLocalizer.Message(C_MESSAGE_SAVE_FAILED, C_TEXT_SAVE_FAILED),
      LError)
  else
  begin
    if FResult.PasswordChanged then
    begin
      // Mesajın ipucu kayıttan gelir; kayıt yoksa İngilizce varsayılan gösterilir.
      LHint := TLocalizer.Hint(C_MESSAGE_PASSWORD_CHANGED);
      if LHint = '' then
        LHint := C_TEXT_SIGN_IN_AGAIN;
      TfrmMessage.Execute(C_MESSAGE_PASSWORD_CHANGED, 1,
        TLocalizer.Message(C_MESSAGE_PASSWORD_CHANGED, C_TEXT_PASSWORD_CHANGED), LHint);
    end;
    ModalResult := mrOk;
  end;
end;

end.
