unit fHotelDetails;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Mask,
  RzEdit,
  RzSpnEdt,
  fJsonDetails;

type
  /// Otel kartının "Operational" sayfası: [common].[Hotels].[Details] kolonundaki JSON'ın "Operationals" nesnesi (eski
  /// programın Otel Detay Bilgileri ekranı). Okuma, yazma ve seçim TfrmJsonDetails'tedir; burada denetimler ile alan
  /// tablosu (C_FIELDS) durur. Seçim listeleri: Sql 088.
  /// İptal kuralları: Day<n> girişe kalan gün, NoShow<n> alınacak gece sayısı. Eski ekran üç satır gösterir;
  /// bazı kayıtlarda beş satır vardır.
  TfrmHotelDetails = class(TfrmJsonDetails)
    sbxDetails: TScrollBox;
    lblSectionContract: TLabel;
    bvlSectionContract: TBevel;
    lblFieldMale: TLabel;
    lblFieldFemale: TLabel;
    lblFieldChild: TLabel;
    lblFieldInfant: TLabel;
    lblFieldMinStay: TLabel;
    lblFieldMinRoom: TLabel;
    lblFieldMaxRoom: TLabel;
    lblFieldSeasonBegin: TLabel;
    lblFieldSeasonEnd: TLabel;
    lblSectionChildren: TLabel;
    bvlSectionChildren: TBevel;
    lblFieldInfantAge: TLabel;
    lblFieldChildAgeMax: TLabel;
    lblSectionLists: TLabel;
    bvlSectionLists: TBevel;
    lblFieldMarkets: TLabel;
    lblFieldCurrencies: TLabel;
    lblFieldLanguages: TLabel;
    lblFieldBoards: TLabel;
    lblFieldCreditCards: TLabel;
    lblFieldOperators: TLabel;
    lblFieldGroups: TLabel;
    lblSectionCancel: TLabel;
    bvlSectionCancel: TBevel;
    lblFieldDay1: TLabel;
    lblFieldNoShow1: TLabel;
    lblSectionNotes: TLabel;
    bvlSectionNotes: TBevel;
    spnMale: TRzSpinEdit;
    spnFemale: TRzSpinEdit;
    spnChild: TRzSpinEdit;
    spnInfant: TRzSpinEdit;
    spnMinStay: TRzSpinEdit;
    spnMinRoom: TRzSpinEdit;
    spnMaxRoom: TRzSpinEdit;
    daySeasonBegin: TEdit;
    daySeasonEnd: TEdit;
    numInfantAge: TEdit;
    numChildAgeMax: TEdit;
    chkInfantAllowed: TCheckBox;
    chkChildAllowed: TCheckBox;
    lstMarkets: TButtonedEdit;
    lstCurrencies: TButtonedEdit;
    lstLanguages: TButtonedEdit;
    lstBoards: TButtonedEdit;
    lstCreditCards: TButtonedEdit;
    lstOperators: TButtonedEdit;
    lstGroups: TButtonedEdit;
    spnDay1: TRzSpinEdit;
    spnNoShow1: TRzSpinEdit;
    spnDay2: TRzSpinEdit;
    spnNoShow2: TRzSpinEdit;
    spnDay3: TRzSpinEdit;
    spnNoShow3: TRzSpinEdit;
    spnDay4: TRzSpinEdit;
    spnNoShow4: TRzSpinEdit;
    spnDay5: TRzSpinEdit;
    spnNoShow5: TRzSpinEdit;
    edtNotes: TEdit;
  protected
    function EntityName: string; override;
    function RootKey: string; override;
    function DetailFields: TArray<TDetailField>; override;
    function DetailsBox: TScrollBox; override;
  end;

implementation

{$R *.dfm}

const
  C_ENTITY_NAME = 'hotels';
  C_ROOT_KEY    = 'Operationals';
  C_FIELDS: array[0..30] of TDetailField = (
    (Control: 'spnMale'; Key: 'Male'),
    (Control: 'spnFemale'; Key: 'Female'),
    (Control: 'spnChild'; Key: 'Child'),
    (Control: 'spnInfant'; Key: 'Infant'),
    (Control: 'spnMinStay'; Key: 'MinStay'),
    (Control: 'spnMinRoom'; Key: 'MinRoom'),
    (Control: 'spnMaxRoom'; Key: 'MaxRoom'),
    (Control: 'daySeasonBegin'; Key: 'SeasonBegin'),
    (Control: 'daySeasonEnd'; Key: 'SeasonEnd'),
    (Control: 'numInfantAge'; Key: 'InfantAge'),
    (Control: 'numChildAgeMax'; Key: 'ChildAgeMax'),
    (Control: 'chkInfantAllowed'; Key: 'InfantAllowed'),
    (Control: 'chkChildAllowed'; Key: 'ChildAllowed'),
    (Control: 'lstMarkets'; Key: 'markets'),
    (Control: 'lstCurrencies'; Key: 'currencies'),
    (Control: 'lstLanguages'; Key: 'languages'),
    (Control: 'lstBoards'; Key: 'boards'),
    (Control: 'lstCreditCards'; Key: 'creditCards'),
    (Control: 'lstOperators'; Key: 'operators'),
    (Control: 'lstGroups'; Key: 'groups'),
    (Control: 'spnDay1'; Key: 'Day1'),
    (Control: 'spnNoShow1'; Key: 'NoShow1'),
    (Control: 'spnDay2'; Key: 'Day2'),
    (Control: 'spnNoShow2'; Key: 'NoShow2'),
    (Control: 'spnDay3'; Key: 'Day3'),
    (Control: 'spnNoShow3'; Key: 'NoShow3'),
    (Control: 'spnDay4'; Key: 'Day4'),
    (Control: 'spnNoShow4'; Key: 'NoShow4'),
    (Control: 'spnDay5'; Key: 'Day5'),
    (Control: 'spnNoShow5'; Key: 'NoShow5'),
    (Control: 'edtNotes'; Key: 'Notes'));

function TfrmHotelDetails.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

function TfrmHotelDetails.RootKey: string;
begin
  Result := C_ROOT_KEY;
end;

function TfrmHotelDetails.DetailFields: TArray<TDetailField>;
var
  LField: TDetailField;
begin
  Result := nil;
  for LField in C_FIELDS do
    Result := Result + [LField];
end;

function TfrmHotelDetails.DetailsBox: TScrollBox;
begin
  Result := sbxDetails;
end;

end.
