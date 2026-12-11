unit fOperationEdit;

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
  /// [operation].[Operations] giriş formu: araç / uçak marka, model, tip ve yakıt tipi.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmOperationEdit = class(TfrmEntityEdit)
    lblFieldNameEN: TLabel;
    lblFieldNameTR: TLabel;
    lblFieldHintEN: TLabel;
    lblFieldHintTR: TLabel;
    lblFieldNameUser: TLabel;
    lblFieldHintUser: TLabel;
    lblFieldCode: TLabel;
    lblFieldTypes: TLabel;
    lblFieldReferenceID: TLabel;
    lblFieldOptionsID: TLabel;
    lblFieldLines: TLabel;
    lblFieldOrder: TLabel;
    lblFieldGroupCode: TLabel;
    lblFieldAlterCode: TLabel;
    lblFieldDateFrom: TLabel;
    lblFieldDateTo: TLabel;
    lblFieldCategory: TLabel;
    lblFieldLevel: TLabel;
    lblFieldTruvaID: TLabel;
    lblFieldIconID: TLabel;
    lblFieldNotes: TLabel;
    edtNameEN: TEdit;
    edtNameTR: TEdit;
    edtHintEN: TEdit;
    edtHintTR: TEdit;
    edtNameUser: TEdit;
    edtHintUser: TEdit;
    edtCode: TEdit;
    spnTypes: TRzSpinEdit;
    lkpReferenceID: TButtonedEdit;
    lkpOptionsID: TButtonedEdit;
    spnLines: TRzSpinEdit;
    spnOrder: TRzSpinEdit;
    edtGroupCode: TEdit;
    edtAlterCode: TEdit;
    dtpDateFrom: TDateTimePicker;
    dtpDateTo: TDateTimePicker;
    spnCategory: TRzSpinEdit;
    spnLevel: TRzSpinEdit;
    spnTruvaID: TRzSpinEdit;
    lkpIconID: TButtonedEdit;
    edtDetails: TEdit;
    txtNotes: TMemo;
    chkStatus: TCheckBox;
  strict private
    procedure ApplyOperationRules;
  protected
    function EntityName: string; override;
    procedure LoadData; override;
  end;

implementation

{$R *.dfm}

uses
  uLocalizer;

const
  C_ENTITY_NAME = 'operations';  // sunucudaki ad (entities uçları)
  // Sözlük türleri (Types = form kaydının Lines değeri; sunucuda [operation].[OperationTypes])
  C_TYPE_AIRCRAFT_MODELS = 1612;
  C_TYPE_VEHICLE_MODELS  = 1632;
  C_TYPE_VEHICLE_TYPES   = 1633;
  // Etiketler
  C_CAP_BRAND    = 12245;   // Brand / Marka
  C_CAP_MODEL    = 12358;   // Model
  C_CAP_MIN_PAX  = 12056;   // Minimum Pax / Minimum Kişi
  C_CAP_LINES    = 12179;   // Lines
  C_CAP_ORDER    = 12239;   // Order / Sıra
  C_TEXT_MAX_PAX = 'Max pax';   // caption kaydı yok

function TfrmOperationEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Türe göre alanları açar / kapatır ve etiketleri yazar (06.12.2026):
//   - Üst kayıt (ReferenceID) modellerde markadır, araç tiplerinde modeldir; diğer türlerde gizlidir.
//   - Kullanım (OptionsID) yalnızca araç tiplerindedir.
//   - Araç model ve tiplerinde Lines / Order en az / en çok kişi sayısıdır; diğerlerinde sıra numarasıdır.
procedure TfrmOperationEdit.ApplyOperationRules;
var
  LHasParent: Boolean;
  LPaxRange: Boolean;
  LType: Integer;
begin
  LType      := RecordType;
  LHasParent := (LType = C_TYPE_AIRCRAFT_MODELS) or (LType = C_TYPE_VEHICLE_MODELS) or
    (LType = C_TYPE_VEHICLE_TYPES);
  LPaxRange  := (LType = C_TYPE_VEHICLE_MODELS) or (LType = C_TYPE_VEHICLE_TYPES);
  lkpReferenceID.Visible      := LHasParent;
  lblFieldReferenceID.Visible := LHasParent;
  if LType = C_TYPE_VEHICLE_TYPES then
    lblFieldReferenceID.Caption := TLocalizer.Caption(C_CAP_MODEL, 'Model')
  else
    lblFieldReferenceID.Caption := TLocalizer.Caption(C_CAP_BRAND, 'Brand');
  lkpOptionsID.Visible      := LType = C_TYPE_VEHICLE_TYPES;
  lblFieldOptionsID.Visible := lkpOptionsID.Visible;
  if LPaxRange then
  begin
    lblFieldLines.Caption := TLocalizer.Caption(C_CAP_MIN_PAX, 'Min pax');
    lblFieldOrder.Caption := C_TEXT_MAX_PAX;
  end
  else
  begin
    lblFieldLines.Caption := TLocalizer.Caption(C_CAP_LINES, 'Lines');
    lblFieldOrder.Caption := TLocalizer.Caption(C_CAP_ORDER, 'Order');
  end;
end;

procedure TfrmOperationEdit.LoadData;
begin
  inherited;
  ApplyOperationRules;
end;

end.
