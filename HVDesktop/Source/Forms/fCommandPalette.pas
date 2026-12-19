unit fCommandPalette;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls;

type
  /// Ctrl+K komut paleti (İ8): kullanıcının açabildiği formlar "Modül › Form" olarak listelenir; yazdıkça
  /// süzülür (büyük / küçük harfe bakılmaz, kelimenin herhangi bir yeri). Yukarı / aşağı ok seçimi taşır,
  /// Enter ya da çift tık seçilen formu açar, Esc kapatır. Kayıtlar bellekteki katalogdan gelir
  /// (TSystemCatalog); sunucuya sorulmaz. Formu açmak çağıranın işidir (TfrmMain.OpenFormInModule).
  TfrmCommandPalette = class(TForm)
    edtFilter: TEdit;
    lstCommands: TListBox;
    procedure edtFilterChange(Sender: TObject);
    procedure edtFilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure lstCommandsDblClick(Sender: TObject);
    procedure lstCommandsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  strict private
    /// Tüm komutların metni ve form numarası (aynı sırada); süzgeçten geçenlerin numaraları.
    FTexts: TArray<string>;
    FFormIds: TArray<Integer>;
    FVisibleIds: TArray<Integer>;
    procedure ApplyFilter;
    procedure Choose;
    procedure LoadCommands;
    procedure MoveSelection(ADelta: Integer);
  public
    /// Paleti gösterir; kullanıcı bir form seçtiyse True ve AFormID.
    class function Execute(out AFormID: Integer): Boolean; static;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows,
  System.Math,
  uAppTheme,
  uLocalizer,
  uSystemCatalog,
  uUserGrants;

const
  C_SEPARATOR = ' › ';

class function TfrmCommandPalette.Execute(out AFormID: Integer): Boolean;
var
  LForm: TfrmCommandPalette;
begin
  AFormID := 0;
  LForm   := TfrmCommandPalette.Create(nil);
  try
    TAppTheme.ApplyTo(LForm);
    TLocalizer.Apply(LForm);
    LForm.Caption            := TLocalizer.Text('CommandPalette.Title', 'Go to');
    LForm.edtFilter.TextHint := TLocalizer.Text('CommandPalette.Hint', 'Type a form or module name');
    LForm.LoadCommands;
    LForm.ApplyFilter;
    Result := (LForm.ShowModal = mrOk) and (LForm.lstCommands.ItemIndex >= 0) and
      (LForm.lstCommands.ItemIndex <= High(LForm.FVisibleIds));
    if Result then
      AFormID := LForm.FVisibleIds[LForm.lstCommands.ItemIndex];
  finally
    LForm.Free;
  end;
end;

// Komutlar: kullanıcının açabildiği formlar, modül sırasıyla.
procedure TfrmCommandPalette.LoadCommands;
var
  LModule: TSystemRow;
  LRow: TSystemRow;
begin
  FTexts   := nil;
  FFormIds := nil;
  for LModule in TSystemCatalog.Rows(C_SYSTEM_TYPE_MODULES) do
  begin
    for LRow in TSystemCatalog.Rows(C_SYSTEM_TYPE_FORMS, LModule.SystemID) do
    begin
      if TUserGrants.CanOpen(LRow.SystemID) then
      begin
        FTexts   := FTexts + [LModule.Name + C_SEPARATOR + LRow.Name];
        FFormIds := FFormIds + [LRow.SystemID];
      end;
    end;
  end;
end;

procedure TfrmCommandPalette.ApplyFilter;
var
  LFilter: string;
  LIndex: Integer;
begin
  LFilter     := Trim(edtFilter.Text).ToUpper;
  FVisibleIds := nil;
  lstCommands.Items.BeginUpdate;
  try
    lstCommands.Items.Clear;
    for LIndex := 0 to High(FTexts) do
    begin
      if (LFilter = '') or FTexts[LIndex].ToUpper.Contains(LFilter) then
      begin
        lstCommands.Items.Add(FTexts[LIndex]);
        FVisibleIds := FVisibleIds + [FFormIds[LIndex]];
      end;
    end;
  finally
    lstCommands.Items.EndUpdate;
  end;
  if lstCommands.Items.Count > 0 then
    lstCommands.ItemIndex := 0;
end;

procedure TfrmCommandPalette.MoveSelection(ADelta: Integer);
begin
  if lstCommands.Items.Count > 0 then
    lstCommands.ItemIndex := EnsureRange(lstCommands.ItemIndex + ADelta, 0, lstCommands.Items.Count - 1);
end;

procedure TfrmCommandPalette.Choose;
begin
  if lstCommands.ItemIndex >= 0 then
    ModalResult := mrOk;
end;

procedure TfrmCommandPalette.edtFilterChange(Sender: TObject);
begin
  ApplyFilter;
end;

// Arama kutusunda oklar listeyi gezer; Enter seçer, Esc kapatır.
procedure TfrmCommandPalette.edtFilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  LHandled: Boolean;
begin
  LHandled := True;
  case Key of
    VK_DOWN:
      MoveSelection(1);
    VK_UP:
      MoveSelection(-1);
    VK_NEXT:
      MoveSelection(lstCommands.Height div Max(1, lstCommands.ItemHeight));
    VK_PRIOR:
      MoveSelection(-(lstCommands.Height div Max(1, lstCommands.ItemHeight)));
    VK_RETURN:
      Choose;
    VK_ESCAPE:
      ModalResult := mrCancel;
  else
    LHandled := False;
  end;
  if LHandled then
    Key := 0;
end;

procedure TfrmCommandPalette.lstCommandsDblClick(Sender: TObject);
begin
  Choose;
end;

procedure TfrmCommandPalette.lstCommandsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    Choose;
  end
  else if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

end.
