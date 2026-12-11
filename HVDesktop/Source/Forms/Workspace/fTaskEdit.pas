unit fTaskEdit;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.WinXCtrls,
  Vcl.ComCtrls,
  Vcl.Mask,
  RzEdit,
  RzSpnEdt,
  fBaseEdit,
  fEntityEdit;

type
  /// [workspace].[Tasks] giriş formu: iş / talep / tekrarlayan iş şablonu.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmTaskEdit = class(TfrmEntityEdit)
    lblFieldTitle: TLabel;
    lblFieldTaskTypeID: TLabel;
    lblFieldProgressID: TLabel;
    lblFieldPriorityID: TLabel;
    lblFieldCompletion: TLabel;
    lblFieldStartAt: TLabel;
    lblFieldDueAt: TLabel;
    lblFieldAssigneeID: TLabel;
    lblFieldDepartmentID: TLabel;
    lblFieldView: TLabel;
    lblFieldParentID: TLabel;
    lblFieldOrder: TLabel;
    lblFieldIconID: TLabel;
    lblFieldNotes: TLabel;
    edtTitle: TEdit;
    lkpTaskTypeID: TButtonedEdit;
    lkpProgressID: TButtonedEdit;
    lkpPriorityID: TButtonedEdit;
    spnCompletion: TRzSpinEdit;
    dtpStartAt: TDateTimePicker;
    dtpDueAt: TDateTimePicker;
    lkpAssigneeID: TButtonedEdit;
    lkpDepartmentID: TButtonedEdit;
    spnView: TRzSpinEdit;
    spnParentID: TRzSpinEdit;
    spnOrder: TRzSpinEdit;
    lkpIconID: TButtonedEdit;
    txtNotes: TMemo;
    chkIsPrivate: TCheckBox;
    chkStatus: TCheckBox;
  protected
    function EntityName: string; override;
    procedure ApplyNewDefaults; override;
  end;

implementation

{$R *.dfm}

uses
  uLabelSets;

const
  C_ENTITY_NAME = 'tasks';  // sunucudaki ad (entities uçları)
  C_VIEW_MY_TASKS     = 1;   // kişisel işler ekranı
  C_SET_TASK_STATUS   = 'TaskStatus';
  C_SET_TASK_PRIORITY = 'TaskPriority';
  C_ORDER_OPEN        = 1;   // TaskStatus setinde Open'ın sırası
  C_ORDER_NORMAL      = 2;   // TaskPriority setinde Normal'in sırası

function TfrmTaskEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Yeni kayıt, açıldığı ekrana göre başlar: My Tasks ekranından açılan iş kişiseldir. Durum Open, öncelik Normal
// seçili gelir (kullanıcı kararı 03.12.2026): öğeler seçim listesinde sıralarından bulunur (caption'ın Order
// değeri); eşleşen öğe yoksa alan boş kalır ve varsayılanı sunucu yazar.
procedure TfrmTaskEdit.ApplyNewDefaults;
var
  LItem: TLabelItem;
begin
  inherited;
  chkIsPrivate.Checked := Round(spnView.Value) = C_VIEW_MY_TASKS;
  for LItem in TLabelSets.Items(C_SET_TASK_STATUS) do
  begin
    if LItem.Order = C_ORDER_OPEN then
      lkpProgressID.Tag := LItem.CaptionID;
  end;
  for LItem in TLabelSets.Items(C_SET_TASK_PRIORITY) do
  begin
    if LItem.Order = C_ORDER_NORMAL then
      lkpPriorityID.Tag := LItem.CaptionID;
  end;
end;

end.
