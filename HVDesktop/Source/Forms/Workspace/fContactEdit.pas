unit fContactEdit;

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
  /// [workspace].[Contacts] giriş formu: iletişim rehberi kaydı.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmContactEdit = class(TfrmEntityEdit)
    lblFieldContactName: TLabel;
    lblFieldOwnerName: TLabel;
    lblFieldTitle: TLabel;
    lblFieldCategoryID: TLabel;
    lblFieldGeographicID: TLabel;
    lblFieldPhone: TLabel;
    lblFieldPhone2: TLabel;
    lblFieldFax: TLabel;
    lblFieldIconID: TLabel;
    lblFieldEmail: TLabel;
    lblFieldOrder: TLabel;
    lblFieldPostalAddress: TLabel;
    lblFieldNotes: TLabel;
    edtSourceType: TEdit;
    edtContactName: TEdit;
    edtOwnerName: TEdit;
    edtTitle: TEdit;
    lkpCategoryID: TButtonedEdit;
    lkpGeographicID: TButtonedEdit;
    edtPhone: TEdit;
    edtPhone2: TEdit;
    edtFax: TEdit;
    lkpIconID: TButtonedEdit;
    edtEmail: TEdit;
    spnOrder: TRzSpinEdit;
    edtPostalAddress: TEdit;
    edtNotes: TEdit;
    chkIsPrivate: TCheckBox;
    chkIsDefault: TCheckBox;
    chkIsSpecial: TCheckBox;
  protected
    function EntityName: string; override;
    procedure LoadData; override;
    function ValidateData(out AMessage: string): Boolean; override;
    function AllowDelete: Boolean; override;
    /// True: kayıt bir karttan gelir (SourceType > 0: otel, operatör, şirket, kullanıcı, kişi).
    function FromCard: Boolean;
  end;

implementation

{$R *.dfm}

uses
  uLocalizer;

const
  C_ENTITY_NAME = 'contacts';  // sunucudaki ad (entities uçları)
  C_CAP_FROM_CARD  = 23683;   // "This contact comes from a card and is edited on that card."
  C_TEXT_FROM_CARD = 'This contact comes from a card and is edited on that card.';

function TfrmContactEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Karttan gelen kayıtlar kartında düzenlenir; rehberde yalnızca görüntülenir. Yeni kayıtta gizli kutu
// tasarımdaki değeriyle (boş) gelir.
function TfrmContactEdit.FromCard: Boolean;
begin
  Result := StrToIntDef(Trim(string(edtSourceType.Text)), 0) > 0;
end;

// Karttan gelen kayıtta kullanıcıya neden değiştiremediği baştan söylenir.
procedure TfrmContactEdit.LoadData;
begin
  inherited;
  if FromCard then
    ShowInfo(TLocalizer.Caption(C_CAP_FROM_CARD, C_TEXT_FROM_CARD));
end;

// Sunucu da reddeder (422); istek gönderilmeden burada durdurulur.
function TfrmContactEdit.ValidateData(out AMessage: string): Boolean;
begin
  Result := inherited ValidateData(AMessage);
  if Result and FromCard then
  begin
    AMessage := TLocalizer.Caption(C_CAP_FROM_CARD, C_TEXT_FROM_CARD);
    Result   := False;
  end;
end;

function TfrmContactEdit.AllowDelete: Boolean;
begin
  Result := inherited AllowDelete and not FromCard;
end;

end.
