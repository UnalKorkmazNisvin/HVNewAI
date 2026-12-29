unit fContactDetails;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids;

type
  /// İletişim detaylarındaki bir ünvan ([system].[Commons] 1193 Contact Names kaydı).
  TContactTitle = record
    ID: Integer;
    Name: string;
  end;

  /// İletişim detayları: bir kartın (şirket; ileride otel ve operatör) [Commons] kolonundaki JSON'ı düzenler.
  /// Giriş formundaki "Communication Details" düğmesinden açılır.
  ///   if TfrmContactDetails.Execute(LJson, LTitles, LAllTitles, 'Company name') then ...  // OK: LJson güncellendi
  /// Form yalnızca metni düzenler, sunucuya yazmaz; kayıt ana formdaki Save ile birlikte yapılır.
  /// JSON yapısı (eski sistemle aynı):
  ///   commonaddress: address, town, city, country, postcode, latitude, longitude, www, taxoffice, taxno, notes,
  ///                  email {main, accounting, eInvoice, ...}, phone {main, ...}, other {main = fax, ...}
  ///   contactnames : [{title = ünvanın CommonID'si, name, email, phone, other, order}]
  /// Formda gösterilmeyen anahtarlar (api, portal ...) ve satırlar olduğu gibi korunur.
  /// email.reservation: otel kartında, rezervasyon maillerinin alıcısıdır (Sql\134 HotelMailAddresses); birden çok
  /// adres ';' ile ayrılır.
  /// Üstte adres alanları, altta ünvan satırları vardır: sol sütun ünvandır ve değiştirilemez; diğer sütunlar
  /// yerinde düzenlenir.
  /// İki kullanım:
  ///   - Ayrı pencere (Execute): alt şeritte OK / Cancel; Company formundaki düğmeden açılır.
  ///   - Sekmeye gömülü (CreateEmbedded, LoadJson, TryGetJson): giriş formunun "Communication Details"
  ///     sekmesi; alt şerit ve alt başlık gizlenir, değişiklikler AOnChange ile ana forma bildirilir.
  TfrmContactDetails = class(TForm)
    lblSubtitle: TLabel;
    lblFieldAddress: TLabel;
    lblFieldTown: TLabel;
    lblFieldCity: TLabel;
    lblFieldCountry: TLabel;
    lblFieldEmail: TLabel;
    lblFieldWww: TLabel;
    lblFieldLatitude: TLabel;
    lblFieldLongitude: TLabel;
    lblFieldPostCode: TLabel;
    lblFieldPhone: TLabel;
    lblFieldFax: TLabel;
    lblFieldTaxOffice: TLabel;
    lblFieldTaxNo: TLabel;
    lblFieldAccountingEmail: TLabel;
    lblFieldEInvoiceEmail: TLabel;
    lblFieldReservationEmail: TLabel;
    lblFieldNotes: TLabel;
    edtAddress: TEdit;
    edtTown: TEdit;
    edtCity: TEdit;
    edtCountry: TEdit;
    edtEmail: TEdit;
    edtWww: TEdit;
    edtLatitude: TEdit;
    edtLongitude: TEdit;
    edtPostCode: TEdit;
    edtPhone: TEdit;
    edtFax: TEdit;
    edtTaxOffice: TEdit;
    edtTaxNo: TEdit;
    edtAccountingEmail: TEdit;
    edtEInvoiceEmail: TEdit;
    edtReservationEmail: TEdit;
    edtNotes: TEdit;
    grdContacts: TStringGrid;
    pnlFooter: TPanel;
    btnOk: TButton;
    btnCancel: TButton;
    procedure btnOkClick(Sender: TObject);
  strict private
    FJson: string;
    /// LoadJson alanları doldururken True: bu sırada değişiklik bildirilmez.
    FLoading: Boolean;
    FOnChange: TNotifyEvent;
    FRoot: TJSONObject;
    /// Grid satırlarının ünvan numaraları (satır sırasıyla).
    FRowTitles: TArray<Integer>;
    function Contacts: TJSONArray;
    procedure EditChanged(Sender: TObject);
    procedure EmbeddedResize(Sender: TObject);
    procedure GridSetEditText(Sender: TObject; ACol: LongInt; ARow: LongInt; const Value: string);
    function FindContact(ATitleID: Integer): TJSONObject;
    function HasRow(ATitleID: Integer): Boolean;
    procedure Fill(const ATitles: TArray<TContactTitle>; const AAllTitles: TArray<TContactTitle>);
    procedure Parse(const AJson: string);
    procedure Read;
  public
    destructor Destroy; override;
    /// Formu AParent içine (ör. bir sekme sayfasına) gömer. Alanlardan biri değişince AOnChange çağrılır.
    class function CreateEmbedded(AParent: TWinControl; AOnChange: TNotifyEvent): TfrmContactDetails; static;
    /// Gömülü kullanım: ACommonsJson'ı gösterir (yeni kayıtta boş metin). Değişiklik bildirilmez.
    procedure LoadJson(const ACommonsJson: string; const ATitles: TArray<TContactTitle>;
      const AAllTitles: TArray<TContactTitle>);
    /// Gömülü kullanım: formdaki değerlerle güncellenmiş JSON. Metin kolona sığmıyorsa False döner
    /// (uyarı metni: TooLongMessage).
    function TryGetJson(out AJson: string): Boolean;
    class function TooLongMessage: string; static;
    /// ACommonsJson formda gösterilir; OK ile kapatılırsa girilen değerlerle güncellenir ve True döner.
    ///   ATitles    : her kartta gösterilen ünvanlar (satır sırasıyla)
    ///   AAllTitles : tüm ünvanlar; kayıtta olup ATitles içinde olmayan dolu satırların adı için
    ///   ASubtitle  : hangi kaydın detayları olduğu (ör. şirket adı)
    class function Execute(var ACommonsJson: string; const ATitles: TArray<TContactTitle>;
      const AAllTitles: TArray<TContactTitle>; const ASubtitle: string): Boolean; static;
    /// ACommonsJson içindeki bir adres değeri (AGroup boşsa doğrudan commonaddress altında; ör. 'email', 'main').
    /// Metin geçerli JSON değilse ya da anahtar yoksa False döner.
    class function TryAddressValue(const ACommonsJson: string; const AGroup: string; const AKey: string;
      out AValue: string): Boolean; static;
  end;

implementation

{$R *.dfm}

uses
  uAppTheme,
  uLocalizer,
  fMessage;

type
  /// Adres alanı: giriş kutusu ve JSON'daki yeri (Group boşsa doğrudan commonaddress altında).
  TAddressField = record
    Control: string;
    Group: string;
    Key: string;
  end;

const
  C_CAP_CONTACT_DETAILS = 18553;  // Communication Details / İletişim Detayları
  // Sütun başlıklarının caption kayıtları
  C_CAP_TITLE = 13077;  // Title / Ünvan
  C_CAP_NAME  = 10587;  // Name / İsim
  C_CAP_EMAIL = 10660;  // E-Mail
  C_CAP_PHONE = 10661;  // Phone / Telefon
  C_CAP_OTHER = 10663;  // Gsm
  C_TITLE_TITLE = 'Title';
  C_TITLE_NAME  = 'Name';
  C_TITLE_EMAIL = 'E-Mail';
  C_TITLE_PHONE = 'Phone';
  C_TITLE_OTHER = 'Gsm';
  C_COL_TITLE = 0;
  C_COL_NAME  = 1;
  C_COL_EMAIL = 2;
  C_COL_PHONE = 3;
  C_COL_OTHER = 4;
  C_FIXED_ROWS = 1;
  C_GRID_GAP_DIVISOR = 2;  // gömülü kullanımda listenin altındaki boşluk: sol kenar boşluğunun yarısı

  C_KEY_ADDRESS  = 'commonaddress';
  C_KEY_CONTACTS = 'contactnames';
  C_KEY_TITLE    = 'title';
  C_KEY_NAME     = 'name';
  C_KEY_EMAIL    = 'email';
  C_KEY_PHONE    = 'phone';
  C_KEY_OTHER    = 'other';
  C_KEY_ORDER    = 'order';
  C_KEY_EINVOICE     = 'eInvoice';
  // Eski kayıtların bir kısmında e-fatura adresi küçük harfli anahtarda durur (bkz. EInvoiceOf).
  C_KEY_EINVOICE_OLD = 'einvoice';

  C_ADDRESS_FIELDS: array[0..16] of TAddressField = (
    (Control: 'edtAddress'; Group: ''; Key: 'address'),
    (Control: 'edtTown'; Group: ''; Key: 'town'),
    (Control: 'edtCity'; Group: ''; Key: 'city'),
    (Control: 'edtCountry'; Group: ''; Key: 'country'),
    (Control: 'edtEmail'; Group: 'email'; Key: 'main'),
    (Control: 'edtWww'; Group: ''; Key: 'www'),
    (Control: 'edtLatitude'; Group: ''; Key: 'latitude'),
    (Control: 'edtLongitude'; Group: ''; Key: 'longitude'),
    (Control: 'edtPostCode'; Group: ''; Key: 'postcode'),
    (Control: 'edtPhone'; Group: 'phone'; Key: 'main'),
    (Control: 'edtFax'; Group: 'other'; Key: 'main'),
    (Control: 'edtTaxOffice'; Group: ''; Key: 'taxoffice'),
    (Control: 'edtTaxNo'; Group: ''; Key: 'taxno'),
    (Control: 'edtAccountingEmail'; Group: 'email'; Key: 'accounting'),
    (Control: 'edtEInvoiceEmail'; Group: C_KEY_EMAIL; Key: C_KEY_EINVOICE),
    (Control: 'edtReservationEmail'; Group: 'email'; Key: 'reservation'),
    (Control: 'edtNotes'; Group: ''; Key: 'notes'));

  // [common].[Company].[Commons] nvarchar(4000): daha uzun metin sunucuda kesilir ve JSON bozulur.
  C_MAX_JSON_LENGTH = 4000;
  // Mesaj kaydı; sabit metin yalnızca kayıt bulunamazsa gösterilir.
  C_MESSAGE_TOO_LONG = 23682;
  C_TEXT_TOO_LONG   = 'The contact details are too long. Please shorten the texts.';
  C_MESSAGE_POS_OK  = 1;

// AParent altındaki AName nesnesi; yoksa (ya da nesne değilse) boş bir nesne eklenir.
function ChildObject(AParent: TJSONObject; const AName: string): TJSONObject;
var
  LPair: TJSONPair;
  LValue: TJSONValue;
begin
  LValue := AParent.GetValue(AName);
  if LValue is TJSONObject then
    Result := TJSONObject(LValue)
  else
  begin
    LPair := AParent.RemovePair(AName);
    LPair.Free;
    Result := TJSONObject.Create;
    AParent.AddPair(AName, Result);
  end;
end;

// Anahtarın metin değeri (sayı da metne çevrilir); anahtar yoksa ya da değer nesne / dizi / null ise boş.
function TextOf(AObject: TJSONObject; const AName: string): string;
var
  LValue: TJSONValue;
begin
  Result := '';
  LValue := AObject.GetValue(AName);
  if (LValue <> nil) and not (LValue is TJSONObject) and not (LValue is TJSONArray) and
    not (LValue is TJSONNull) then
    Result := LValue.Value;
end;

// E-fatura adresi: yeni anahtar boşsa eski anahtardaki. Yalnızca yenisi okunsaydı kutu boş görünür, kayıtta da eski
// adres silinirdi.
function EInvoiceOf(AEmail: TJSONObject): string;
begin
  Result := Trim(TextOf(AEmail, C_KEY_EINVOICE));
  if Result = '' then
    Result := Trim(TextOf(AEmail, C_KEY_EINVOICE_OLD));
end;

// Anahtara metin yazar. Değer aynıysa dokunulmaz (sayı olarak duran değer sayı kalır, anahtarın yeri değişmez).
procedure SetText(AObject: TJSONObject; const AName: string; const AText: string);
var
  LPair: TJSONPair;
begin
  if (AObject.GetValue(AName) = nil) or (TextOf(AObject, AName) <> AText) then
  begin
    LPair := AObject.RemovePair(AName);
    LPair.Free;
    AObject.AddPair(AName, AText);
  end;
end;

// Satırda ad, e-posta ya da telefon girilmişse True.
function HasData(AContact: TJSONObject): Boolean;
begin
  Result := (TextOf(AContact, C_KEY_NAME) <> '') or (TextOf(AContact, C_KEY_EMAIL) <> '') or
    (TextOf(AContact, C_KEY_PHONE) <> '') or (TextOf(AContact, C_KEY_OTHER) <> '');
end;

// Ünvanın adı; listede yoksa numarası gösterilir.
function TitleName(const ATitles: TArray<TContactTitle>; ATitleID: Integer): string;
var
  LTitle: TContactTitle;
begin
  Result := IntToStr(ATitleID);
  for LTitle in ATitles do
  begin
    if LTitle.ID = ATitleID then
      Result := LTitle.Name;
  end;
end;

destructor TfrmContactDetails.Destroy;
begin
  FRoot.Free;
  inherited;
end;

class function TfrmContactDetails.Execute(var ACommonsJson: string; const ATitles: TArray<TContactTitle>;
  const AAllTitles: TArray<TContactTitle>; const ASubtitle: string): Boolean;
var
  LForm: TfrmContactDetails;
begin
  LForm := TfrmContactDetails.Create(nil);
  try
    TAppTheme.ApplyTo(LForm);
    // Etiketlerin ve düğmelerin metni Tag (CaptionID) üzerinden gelir.
    TLocalizer.Apply(LForm);
    LForm.Caption                := TLocalizer.Caption(C_CAP_CONTACT_DETAILS, LForm.Caption);
    LForm.lblSubtitle.Caption    := ASubtitle;
    LForm.lblSubtitle.Font.Color := C_COLOR_TEXT_SECONDARY;
    LForm.Parse(ACommonsJson);
    LForm.Fill(ATitles, AAllTitles);
    Result := LForm.ShowModal = mrOk;
    if Result then
      ACommonsJson := LForm.FJson;
  finally
    LForm.Free;
  end;
end;

class function TfrmContactDetails.TryAddressValue(const ACommonsJson: string; const AGroup: string;
  const AKey: string; out AValue: string): Boolean;
var
  LRoot: TJSONValue;
  LSource: TJSONValue;
begin
  AValue := '';
  Result := False;
  LRoot  := TJSONObject.ParseJSONValue(ACommonsJson);
  try
    LSource := nil;
    if LRoot is TJSONObject then
      LSource := TJSONObject(LRoot).GetValue(C_KEY_ADDRESS);
    if (LSource is TJSONObject) and (AGroup <> '') then
      LSource := TJSONObject(LSource).GetValue(AGroup);
    if (LSource is TJSONObject) and (TJSONObject(LSource).GetValue(AKey) <> nil) then
    begin
      AValue := TextOf(TJSONObject(LSource), AKey);
      Result := True;
    end;
  finally
    LRoot.Free;
  end;
end;

class function TfrmContactDetails.CreateEmbedded(AParent: TWinControl;
  AOnChange: TNotifyEvent): TfrmContactDetails;
var
  LIndex: Integer;
begin
  Result := TfrmContactDetails.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    // Ünvan listesi sayfanın altına kadar uzar; boyutu EmbeddedResize içinde verilir. (Çapa kullanılmaz: form
    // henüz penceresizken çapanın hesabı başlık çubuklu boyuta göre yapılır ve liste sayfadan kısa kalır.)
    Result.OnResize := Result.EmbeddedResize;
    Result.Parent := AParent;
    Result.Align  := alClient;
    TAppTheme.ApplyTo(Result);
    TLocalizer.Apply(Result);
    Result.lblSubtitle.Visible := False;
    Result.pnlFooter.Visible   := False;
    Result.FOnChange           := AOnChange;
    for LIndex := 0 to Result.ComponentCount - 1 do
    begin
      if Result.Components[LIndex] is TEdit then
        TEdit(Result.Components[LIndex]).OnChange := Result.EditChanged;
    end;
    Result.grdContacts.OnSetEditText := Result.GridSetEditText;
    Result.Visible := True;
    Result.EmbeddedResize(nil);
  except
    Result.Free;
    raise;
  end;
end;

// Gömülü kullanım: ünvan listesi sayfanın alt kenarına kadar uzar (alt şerit gizlidir). Genişliği tasarımdaki
// gibi kalır: sütunlar ona göre ayarlıdır.
procedure TfrmContactDetails.EmbeddedResize(Sender: TObject);
begin
  grdContacts.Height := ClientHeight - grdContacts.Top - grdContacts.Left div C_GRID_GAP_DIVISOR;
end;

procedure TfrmContactDetails.EditChanged(Sender: TObject);
begin
  if not FLoading and Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TfrmContactDetails.GridSetEditText(Sender: TObject; ACol: LongInt; ARow: LongInt; const Value: string);
begin
  EditChanged(Sender);
end;

procedure TfrmContactDetails.LoadJson(const ACommonsJson: string; const ATitles: TArray<TContactTitle>;
  const AAllTitles: TArray<TContactTitle>);
begin
  FLoading := True;
  try
    Parse(ACommonsJson);
    Fill(ATitles, AAllTitles);
  finally
    FLoading := False;
  end;
end;

function TfrmContactDetails.TryGetJson(out AJson: string): Boolean;
begin
  Read;
  AJson  := FRoot.ToJSON;
  Result := Length(AJson) <= C_MAX_JSON_LENGTH;
end;

class function TfrmContactDetails.TooLongMessage: string;
begin
  Result := TLocalizer.Message(C_MESSAGE_TOO_LONG, C_TEXT_TOO_LONG);
end;

// Metin geçerli bir JSON nesnesi değilse (yeni kayıt, boş kolon) boş bir nesneyle başlanır.
procedure TfrmContactDetails.Parse(const AJson: string);
var
  LValue: TJSONValue;
begin
  FreeAndNil(FRoot);
  LValue := TJSONObject.ParseJSONValue(AJson);
  if LValue is TJSONObject then
    FRoot := TJSONObject(LValue)
  else
  begin
    LValue.Free;
    FRoot := TJSONObject.Create;
  end;
end;

// contactnames dizisi; yoksa boş bir dizi eklenir.
function TfrmContactDetails.Contacts: TJSONArray;
var
  LPair: TJSONPair;
  LValue: TJSONValue;
begin
  LValue := FRoot.GetValue(C_KEY_CONTACTS);
  if LValue is TJSONArray then
    Result := TJSONArray(LValue)
  else
  begin
    LPair := FRoot.RemovePair(C_KEY_CONTACTS);
    LPair.Free;
    Result := TJSONArray.Create;
    FRoot.AddPair(C_KEY_CONTACTS, Result);
  end;
end;

// Ünvanın dizideki satırı; yoksa nil. Aynı ünvan birden çok kez varsa dolu olan satır seçilir.
function TfrmContactDetails.FindContact(ATitleID: Integer): TJSONObject;
var
  LArray: TJSONArray;
  LIndex: Integer;
  LItem: TJSONObject;
  LTitle: string;
begin
  Result := nil;
  LTitle := IntToStr(ATitleID);
  LArray := Contacts;
  for LIndex := 0 to LArray.Count - 1 do
  begin
    if LArray.Items[LIndex] is TJSONObject then
    begin
      LItem := TJSONObject(LArray.Items[LIndex]);
      if (TextOf(LItem, C_KEY_TITLE) = LTitle) and
        ((Result = nil) or (not HasData(Result) and HasData(LItem))) then
        Result := LItem;
    end;
  end;
end;

function TfrmContactDetails.HasRow(ATitleID: Integer): Boolean;
var
  LID: Integer;
begin
  Result := False;
  for LID in FRowTitles do
    Result := Result or (LID = ATitleID);
end;

procedure TfrmContactDetails.Fill(const ATitles: TArray<TContactTitle>;
  const AAllTitles: TArray<TContactTitle>);
var
  LAddress: TJSONObject;
  LArray: TJSONArray;
  LField: TAddressField;
  LID: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LNames: TArray<string>;
  LSource: TJSONObject;
  LTitle: TContactTitle;
begin
  // Adres alanları
  LAddress := ChildObject(FRoot, C_KEY_ADDRESS);
  for LField in C_ADDRESS_FIELDS do
  begin
    LSource := LAddress;
    if LField.Group <> '' then
      LSource := ChildObject(LAddress, LField.Group);
    (FindComponent(LField.Control) as TEdit).Text := TextOf(LSource, LField.Key);
  end;
  edtEInvoiceEmail.Text := EInvoiceOf(ChildObject(LAddress, C_KEY_EMAIL));
  // Satırlar: önce her kartta gösterilen ünvanlar, ardından kayıtta dolu olan diğer ünvanlar.
  FRowTitles := nil;
  LNames     := nil;
  for LTitle in ATitles do
  begin
    FRowTitles := FRowTitles + [LTitle.ID];
    LNames     := LNames + [LTitle.Name];
  end;
  LArray := Contacts;
  for LIndex := 0 to LArray.Count - 1 do
  begin
    if LArray.Items[LIndex] is TJSONObject then
    begin
      LItem := TJSONObject(LArray.Items[LIndex]);
      LID   := StrToIntDef(TextOf(LItem, C_KEY_TITLE), 0);
      if (LID > 0) and HasData(LItem) and not HasRow(LID) then
      begin
        FRowTitles := FRowTitles + [LID];
        LNames     := LNames + [TitleName(AAllTitles, LID)];
      end;
    end;
  end;
  // Grid en az bir veri satırıyla durur (sabit satırdan fazla satır gerekir); ünvan yoksa satır boştur.
  if Length(FRowTitles) = 0 then
    grdContacts.RowCount := C_FIXED_ROWS + 1
  else
    grdContacts.RowCount := C_FIXED_ROWS + Length(FRowTitles);
  grdContacts.Cells[C_COL_TITLE, 0] := TLocalizer.Caption(C_CAP_TITLE, C_TITLE_TITLE);
  grdContacts.Cells[C_COL_NAME, 0]  := TLocalizer.Caption(C_CAP_NAME, C_TITLE_NAME);
  grdContacts.Cells[C_COL_EMAIL, 0] := TLocalizer.Caption(C_CAP_EMAIL, C_TITLE_EMAIL);
  grdContacts.Cells[C_COL_PHONE, 0] := TLocalizer.Caption(C_CAP_PHONE, C_TITLE_PHONE);
  grdContacts.Cells[C_COL_OTHER, 0] := TLocalizer.Caption(C_CAP_OTHER, C_TITLE_OTHER);
  for LIndex := 0 to High(FRowTitles) do
  begin
    grdContacts.Cells[C_COL_TITLE, LIndex + C_FIXED_ROWS] := LNames[LIndex];
    // Önceki kayıttan kalan metinler silinir (form aynı pencerede başka bir kayıtla yeniden doldurulabilir).
    grdContacts.Cells[C_COL_NAME, LIndex + C_FIXED_ROWS]  := '';
    grdContacts.Cells[C_COL_EMAIL, LIndex + C_FIXED_ROWS] := '';
    grdContacts.Cells[C_COL_PHONE, LIndex + C_FIXED_ROWS] := '';
    grdContacts.Cells[C_COL_OTHER, LIndex + C_FIXED_ROWS] := '';
    LItem := FindContact(FRowTitles[LIndex]);
    if LItem <> nil then
    begin
      grdContacts.Cells[C_COL_NAME, LIndex + C_FIXED_ROWS]  := TextOf(LItem, C_KEY_NAME);
      grdContacts.Cells[C_COL_EMAIL, LIndex + C_FIXED_ROWS] := TextOf(LItem, C_KEY_EMAIL);
      grdContacts.Cells[C_COL_PHONE, LIndex + C_FIXED_ROWS] := TextOf(LItem, C_KEY_PHONE);
      grdContacts.Cells[C_COL_OTHER, LIndex + C_FIXED_ROWS] := TextOf(LItem, C_KEY_OTHER);
    end;
  end;
end;

// Formdaki değerleri JSON'a yazar. Gösterilmeyen anahtarlara ve satırlara dokunulmaz.
procedure TfrmContactDetails.Read;
var
  LAddress: TJSONObject;
  LEInvoice: string;
  LEmail: TJSONObject;
  LField: TAddressField;
  LIndex: Integer;
  LItem: TJSONObject;
  LTarget: TJSONObject;
begin
  LAddress  := ChildObject(FRoot, C_KEY_ADDRESS);
  LEmail    := ChildObject(LAddress, C_KEY_EMAIL);
  LEInvoice := EInvoiceOf(LEmail);
  for LField in C_ADDRESS_FIELDS do
  begin
    LTarget := LAddress;
    if LField.Group <> '' then
      LTarget := ChildObject(LAddress, LField.Group);
    SetText(LTarget, LField.Key, Trim((FindComponent(LField.Control) as TEdit).Text));
  end;
  // Eski anahtar yalnızca adres formda değiştirildiyse güncellenir.
  if (LEmail.GetValue(C_KEY_EINVOICE_OLD) <> nil) and (Trim(edtEInvoiceEmail.Text) <> LEInvoice) then
    SetText(LEmail, C_KEY_EINVOICE_OLD, Trim(edtEInvoiceEmail.Text));
  for LIndex := 0 to High(FRowTitles) do
  begin
    LItem := FindContact(FRowTitles[LIndex]);
    if LItem = nil then
    begin
      // Yeni satır dizinin sonuna eklenir: var olan satırların sırası (eski sistem sıra numarasıyla okur) bozulmaz.
      LItem := TJSONObject.Create;
      Contacts.AddElement(LItem);
      LItem.AddPair(C_KEY_TITLE, IntToStr(FRowTitles[LIndex]));
      LItem.AddPair(C_KEY_ORDER, TJSONNumber.Create(LIndex + 1));
    end;
    SetText(LItem, C_KEY_NAME, Trim(grdContacts.Cells[C_COL_NAME, LIndex + C_FIXED_ROWS]));
    SetText(LItem, C_KEY_EMAIL, Trim(grdContacts.Cells[C_COL_EMAIL, LIndex + C_FIXED_ROWS]));
    SetText(LItem, C_KEY_PHONE, Trim(grdContacts.Cells[C_COL_PHONE, LIndex + C_FIXED_ROWS]));
    SetText(LItem, C_KEY_OTHER, Trim(grdContacts.Cells[C_COL_OTHER, LIndex + C_FIXED_ROWS]));
  end;
end;

procedure TfrmContactDetails.btnOkClick(Sender: TObject);
var
  LJson: string;
begin
  Read;
  LJson := FRoot.ToJSON;
  if Length(LJson) > C_MAX_JSON_LENGTH then
    TfrmMessage.Execute(C_MESSAGE_TOO_LONG, C_MESSAGE_POS_OK, TooLongMessage)
  else
  begin
    FJson       := LJson;
    ModalResult := mrOk;
  end;
end;

end.
