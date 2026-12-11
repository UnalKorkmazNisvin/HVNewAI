unit fNoteEdit;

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
  /// [workspace].[Notes] giriş formu: not / vardiya devir notu / mesaj şablonu.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmNoteEdit = class(TfrmEntityEdit)
    lblFieldTitle: TLabel;
    lblFieldBody: TLabel;
    lblFieldNoteDate: TLabel;
    lblFieldDepartmentID: TLabel;
    lblFieldView: TLabel;
    lblFieldIconID: TLabel;
    edtTitle: TEdit;
    txtBody: TMemo;
    dtpNoteDate: TDateTimePicker;
    lkpDepartmentID: TButtonedEdit;
    spnView: TRzSpinEdit;
    lkpIconID: TButtonedEdit;
    chkIsPinned: TCheckBox;
    chkIsPrivate: TCheckBox;
    chkStatus: TCheckBox;
  protected
    function EntityName: string; override;
    procedure ApplyNewDefaults; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'notes';  // sunucudaki ad (entities uçları)
  C_VIEW_MY_NOTES = 1;   // kişisel notlar ekranı
  C_VIEW_HANDOVER = 2;   // vardiya devir notları ekranı

function TfrmNoteEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Yeni kayıt, açıldığı ekrana göre başlar: My Notes ekranından açılan not kişiseldir; devir notunun günü
// bugündür (vardiya günü).
procedure TfrmNoteEdit.ApplyNewDefaults;
var
  LView: Integer;
begin
  inherited;
  LView := Round(spnView.Value);
  chkIsPrivate.Checked := LView = C_VIEW_MY_NOTES;
  if LView = C_VIEW_HANDOVER then
  begin
    dtpNoteDate.Date    := Date;
    dtpNoteDate.Checked := True;
  end;
end;

end.
