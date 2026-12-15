unit fScreenDefEdit;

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
  fEntityEdit,
  uEditGrid;

type
  /// [system].[ScreenDefs] giriş formu: liste ekranı tanımı, sütunları ve seçim kutusu seçenekleri.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmScreenDefEdit = class(TfrmEntityEdit)
    pgcMain: TPageControl;
    tabGeneral: TTabSheet;
    tabSide: TTabSheet;
    tabFilter: TTabSheet;
    tabColumns: TTabSheet;
    tabOptions: TTabSheet;
    lblFieldEntity: TLabel;
    lblFieldTypeValue: TLabel;
    lblFieldTitle: TLabel;
    lblFieldFormID: TLabel;
    lblFieldKeyField: TLabel;
    lblFieldTypeFilter: TLabel;
    lblFieldSideEntity: TLabel;
    lblFieldSideTypeValue: TLabel;
    lblFieldSideTypeField: TLabel;
    lblFieldSideKeyField: TLabel;
    lblFieldSideFilterField: TLabel;
    lblFieldSideCaptionID: TLabel;
    lblFieldSideTitle: TLabel;
    lblFieldFilterField: TLabel;
    lblFieldFilterCaptionID: TLabel;
    lblFieldFilterTitle: TLabel;
    lblFieldFilterLabelSet: TLabel;
    lblFieldFilterEntity: TLabel;
    lblFieldFilterEntityType: TLabel;
    lblFieldFilterDefault: TLabel;
    edtEntity: TEdit;
    spnTypeValue: TRzSpinEdit;
    edtTitle: TEdit;
    lkpFormID: TButtonedEdit;
    edtKeyField: TEdit;
    edtTypeFilter: TEdit;
    edtColumnsJson: TEdit;
    edtOptionsJson: TEdit;
    edtSideEntity: TEdit;
    spnSideTypeValue: TRzSpinEdit;
    edtSideTypeField: TEdit;
    edtSideKeyField: TEdit;
    edtSideFilterField: TEdit;
    spnSideCaptionID: TRzSpinEdit;
    edtSideTitle: TEdit;
    edtFilterField: TEdit;
    spnFilterCaptionID: TRzSpinEdit;
    edtFilterTitle: TEdit;
    edtFilterLabelSet: TEdit;
    edtFilterEntity: TEdit;
    spnFilterEntityType: TRzSpinEdit;
    spnFilterDefault: TRzSpinEdit;
    chkHasLanguage: TCheckBox;
    chkHasSubTypes: TCheckBox;
    chkServerOrder: TCheckBox;
    chkSideFlat: TCheckBox;
    chkFilterApplyToSide: TCheckBox;
  strict private
    /// Sütunlar ve seçim kutusu seçenekleri tabloları (sekmelere gömülü; ilk yüklemede oluşturulur, forma aittir).
    FColumns: TEditGrid;
    FOptions: TEditGrid;
  protected
    function EntityName: string; override;
    procedure LoadData; override;
    function ValidateData(out AMessage: string): Boolean; override;
    procedure CollectData; override;
  end;

implementation

{$R *.dfm}

uses
  uLocalizer;

const
  C_ENTITY_NAME = 'screendefs';  // sunucudaki ad (entities uçları)
  // Tabloların JSON alanları (yordamdaki @ColumnsJson / @OptionsJson; GetScreenDefItem ColumnsJson / OptionsJson)
  C_COLUMN_FIELDS: array[0..3] of string = ('FieldName', 'Title', 'Width', 'CaptionID');
  C_COLUMN_NUMBERS: array[0..1] of string = ('Width', 'CaptionID');
  C_OPTION_FIELDS: array[0..2] of string = ('Value', 'CaptionID', 'Text');
  C_OPTION_NUMBERS: array[0..1] of string = ('Value', 'CaptionID');

function TfrmScreenDefEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

procedure TfrmScreenDefEdit.LoadData;
begin
  inherited;
  if FColumns = nil then
  begin
    FColumns := TEditGrid.CreateOn(Self, tabColumns, C_COLUMN_FIELDS,
      [TLocalizer.Text('ScreenEdit.FieldName', 'Field name'), TLocalizer.Text('ScreenEdit.Title', 'Title'),
       TLocalizer.Text('ScreenEdit.Width', 'Width'), TLocalizer.Text('ScreenEdit.CaptionID', 'Caption ID')],
      [160, 200, 70, 90], C_COLUMN_NUMBERS, ControlChanged);
    FOptions := TEditGrid.CreateOn(Self, tabOptions, C_OPTION_FIELDS,
      [TLocalizer.Text('ScreenEdit.Value', 'Value'), TLocalizer.Text('ScreenEdit.CaptionID', 'Caption ID'),
       TLocalizer.Text('ScreenEdit.Text', 'Text')], [90, 90, 250], C_OPTION_NUMBERS, ControlChanged);
  end;
  FColumns.LoadJson(edtColumnsJson.Text);
  FOptions.LoadJson(edtOptionsJson.Text);
end;

function TfrmScreenDefEdit.ValidateData(out AMessage: string): Boolean;
var
  LJson: string;
begin
  Result := inherited ValidateData(AMessage);
  if Result and (FColumns <> nil) then
  begin
    Result := FColumns.TryGetJson(LJson, AMessage);
    if Result and FColumns.IsEmpty then
    begin
      AMessage := TLocalizer.Text('ScreenEdit.NoColumns', 'At least one column is required.');
      FColumns.Activate;
      Result := False;
    end;
  end;
  if Result and (FOptions <> nil) then
    Result := FOptions.TryGetJson(LJson, AMessage);
end;

// Kaydetmeden önce tablolar JSON olarak gizli kutulara yazılır; kayıtla birlikte gider.
procedure TfrmScreenDefEdit.CollectData;
var
  LJson: string;
  LMessage: string;
begin
  if (FColumns <> nil) and FColumns.TryGetJson(LJson, LMessage) then
    edtColumnsJson.Text := LJson;
  if (FOptions <> nil) and FOptions.TryGetJson(LJson, LMessage) then
    edtOptionsJson.Text := LJson;
  inherited;
end;

end.
