unit uShortcuts;

interface

uses
  Winapi.Messages,
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Vcl.Forms;

type
  /// Ortak kısayollar (İ8). Tablo kılavuzda ve HV-Gelistirme-Kurallari.md'de:
  ///   Ctrl+N  scNew      yeni kayıt        (bağlanan düğme tıklanır)
  ///   Ctrl+S  scSave     kaydet            (bağlanan düğme tıklanır)
  ///   Ctrl+F  scSearch   arama kutusuna git (bağlanan kutu odaklanır, metni seçilir)
  ///   F5      scRefresh  yenile            (bağlanan düğme tıklanır)
  ///   Ctrl+K  scPalette  komut paleti      (ana formun verdiği OnPalette; açık bir modal pencere yokken)
  ///   Esc     -          kapat / vazgeç: düğmenin Cancel özelliğiyle (VCL), burada bağlanmaz.
  TShortcutCommand = (scNone, scNew, scSave, scSearch, scRefresh, scPalette);

  /// Kullanım: form oluşturulurken komutlar düğme / kutuyla eşlenir:
  ///   TShortcuts.Bind(Self, scNew, btnNew);
  ///   TShortcuts.Bind(Self, scSearch, edtSearch);
  /// Tuşa basılınca odaktaki denetimden başlayarak üst denetimlere çıkılır; komutu bağlamış ilk formda,
  /// denetim görünür ve etkinse komut çalışır. Böylece ana forma gömülü bir listede F5 o listeyi yeniler,
  /// liste dışında Ctrl+F ana formun arama kutusuna gider. Install, ana form açılırken bir kez çağrılır.
  TShortcuts = class
  strict private
    class var FOnPalette: TProc;
    class procedure AppShortCut(var Msg: TWMKey; var Handled: Boolean);
  public
    /// Tuş birleşiminin komutu; kısayol değilse scNone.
    class function CommandOf(AKey: Word; AShift: TShiftState): TShortcutCommand; static;
    class procedure Bind(AForm: TCustomForm; ACommand: TShortcutCommand; AControl: TControl); static;
    /// Komutu odaktaki denetimin formlarında arar ve çalıştırır; çalıştırıldıysa True.
    class function Execute(ACommand: TShortcutCommand): Boolean; static;
    class procedure Install; static;
    class property OnPalette: TProc read FOnPalette write FOnPalette;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.StdCtrls;

type
  /// Formun kısayol eşlemesi: formun sahip olduğu bir bileşen (form serbest bırakılınca kendisi de gider).
  /// Eşlenen denetim formdan önce serbest bırakılırsa eşleme silinir (FreeNotification).
  TShortcutBinding = class(TComponent)
  strict private
    FControls: array[TShortcutCommand] of TControl;
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    procedure SetControl(ACommand: TShortcutCommand; AControl: TControl);
    function Control(ACommand: TShortcutCommand): TControl;
  end;

procedure TShortcutBinding.Notification(AComponent: TComponent; AOperation: TOperation);
var
  LCommand: TShortcutCommand;
begin
  inherited;
  if AOperation = opRemove then
  begin
    for LCommand := Low(TShortcutCommand) to High(TShortcutCommand) do
    begin
      if FControls[LCommand] = AComponent then
        FControls[LCommand] := nil;
    end;
  end;
end;

procedure TShortcutBinding.SetControl(ACommand: TShortcutCommand; AControl: TControl);
begin
  FControls[ACommand] := AControl;
  if AControl <> nil then
    AControl.FreeNotification(Self);
end;

function TShortcutBinding.Control(ACommand: TShortcutCommand): TControl;
begin
  Result := FControls[ACommand];
end;

// Formun eşleme bileşeni; yoksa ve ACreate ise oluşturulur.
function BindingOf(AForm: TCustomForm; ACreate: Boolean): TShortcutBinding;
var
  LIndex: Integer;
begin
  Result := nil;
  for LIndex := 0 to AForm.ComponentCount - 1 do
  begin
    if (Result = nil) and (AForm.Components[LIndex] is TShortcutBinding) then
      Result := TShortcutBinding(AForm.Components[LIndex]);
  end;
  if (Result = nil) and ACreate then
    Result := TShortcutBinding.Create(AForm);
end;

// Denetim kullanılabilir mi: kendisi ve üstleri görünür ve etkin (pencereli denetimde CanFocus bunu söyler).
function IsUsable(AControl: TControl): Boolean;
begin
  if AControl is TWinControl then
    Result := TWinControl(AControl).CanFocus
  else
    Result := (AControl <> nil) and AControl.Visible and AControl.Enabled;
end;

procedure RunControl(ACommand: TShortcutCommand; AControl: TControl);
begin
  if ACommand = scSearch then
  begin
    TWinControl(AControl).SetFocus;
    if AControl is TCustomEdit then
      TCustomEdit(AControl).SelectAll;
  end
  else if AControl is TButton then
    TButton(AControl).Click;
end;

// Komutu bağlamış ve denetimi kullanılabilir ilk form: odaktaki denetimden üst denetimlere doğru aranır.
function FindBoundControl(ACommand: TShortcutCommand): TControl;
var
  LBinding: TShortcutBinding;
  LControl: TControl;
begin
  Result   := nil;
  LControl := Screen.ActiveControl;
  if LControl = nil then
    LControl := Screen.ActiveForm;
  while (LControl <> nil) and (Result = nil) do
  begin
    if LControl is TCustomForm then
    begin
      LBinding := BindingOf(TCustomForm(LControl), False);
      if (LBinding <> nil) and IsUsable(LBinding.Control(ACommand)) then
        Result := LBinding.Control(ACommand);
    end;
    LControl := LControl.Parent;
  end;
end;

class function TShortcuts.CommandOf(AKey: Word; AShift: TShiftState): TShortcutCommand;
const
  C_CTRL_ONLY: TShiftState = [ssCtrl];
begin
  Result := scNone;
  if (AKey = VK_F5) and (AShift = []) then
    Result := scRefresh
  else if AShift = C_CTRL_ONLY then
  begin
    case AKey of
      Ord('N'): Result := scNew;
      Ord('S'): Result := scSave;
      Ord('F'): Result := scSearch;
      Ord('K'): Result := scPalette;
    end;
  end;
end;

class procedure TShortcuts.Bind(AForm: TCustomForm; ACommand: TShortcutCommand; AControl: TControl);
begin
  if (AForm = nil) or (ACommand in [scNone, scPalette]) then
    Exit;
  BindingOf(AForm, True).SetControl(ACommand, AControl);
end;

class function TShortcuts.Execute(ACommand: TShortcutCommand): Boolean;
var
  LFound: TControl;
begin
  Result := False;
  if ACommand = scNone then
    Exit;
  LFound := nil;
  if ACommand = scPalette then
  begin
    // Palet yalnızca ana formun üzerinde modal pencere yokken açılır.
    Result := Assigned(FOnPalette) and (Screen.ActiveForm = Application.MainForm);
    if Result then
      FOnPalette();
  end
  else
    LFound := FindBoundControl(ACommand);
  if LFound <> nil then
  begin
    Result := True;
    RunControl(ACommand, LFound);
  end;
end;

class procedure TShortcuts.AppShortCut(var Msg: TWMKey; var Handled: Boolean);
begin
  if not Handled then
    Handled := Execute(CommandOf(Msg.CharCode, KeyDataToShiftState(Msg.KeyData)));
end;

class procedure TShortcuts.Install;
begin
  Application.OnShortCut := AppShortCut;
end;

end.
