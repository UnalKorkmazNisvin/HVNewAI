unit uContactDetails;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  fContactDetails;

type
  /// İletişim detaylarıyla aynı bilgiyi taşıyan alan: giriş formundaki kutu ve Commons JSON'ındaki yeri
  /// (Group boşsa doğrudan commonaddress altında; ör. Group 'email', Key 'main').
  TContactMirror = record
    Control: string;
    Group: string;
    Key: string;
  end;

  /// Giriş formlarının "Communication Details" düğmesi için ortak işlemler (şirket, işyeri, operatör, otel).
  /// Kartın iletişim bilgileri [Commons] kolonundaki JSON'dadır ve ayrı formda düzenlenir (TfrmContactDetails).
  /// Kurallar (01.12.2026):
  ///   - İletişim detayları esastır: aynı bilgiyi taşıyan kolonlar (vergi no, e-posta, telefon ...) sunucuda
  ///     JSON'dan yazılır. Bu alanlar ana formda varsa yalnızca gösterilir (Lock) ve detaylar değişince
  ///     güncellenir (Edit).
  ///   - Ünvan satırları Commons 1193 (Contact Names) kayıtlarıdır; Level = 1 olanlar her kartta gösterilir.
  ///   - Sekmeli formlarda (Compania, Operators, Hotels) iletişim detayları ayrı pencere değil formun bir
  ///     sayfasıdır (CreateTab, LoadTab); JSON kaydederken sayfadan okunur (TfrmContactDetails.TryGetJson).
  ///     Bu kodu form üreteci yazar (Tools\gen_entity_form.py, 'contact' sekmesi).
  /// Düğmeyle kullanım (TfrmEntityEdit'ten türeyen formda; Company):
  ///   FetchData        : inherited; TContactDetails.Preload;
  ///   LoadData         : inherited; TContactDetails.Lock(Self, C_MIRROR_FIELDS);
  ///   DetailsCaptionID : Result := TContactDetails.C_CAPTION_ID;
  ///   ShowDetails      : TContactDetails.Edit(Self, edtCommons, edtCompanyName.Text, C_MIRROR_FIELDS);
  TContactDetails = class
  public
    const
      C_CAPTION_ID   = 18553;   // Communication Details / İletişim Detayları
      C_CAPTION_TEXT = 'Communication Details';
    /// Ünvan listelerini önbelleğe alır (önbellekteyse sunucuya gidilmez). Arka plan thread'inden çağrılabilir.
    class procedure Preload; static;
    /// ACommons kutusundaki JSON'ı iletişim detayları formunda açar. OK ile dönülürse metin ACommons kutusuna,
    /// AMirror alanlarının değerleri de kendi kutularına yazılır (JSON'da olmayan anahtarın kutusu değişmez)
    /// ve True döner. Kayıt ana formdaki Save ile yapılır.
    class function Edit(AForm: TForm; ACommons: TEdit; const ASubtitle: string;
      const AMirror: array of TContactMirror): Boolean; static;
    /// Sekmeli formlar: iletişim detaylarını AParent sayfasına gömer; alanlar değişince AOnChange çağrılır
    /// (giriş formunun ControlChanged metodu). Dönen form AParent'a aittir, ayrıca serbest bırakılmaz.
    class function CreateTab(AParent: TWinControl; AOnChange: TNotifyEvent): TfrmContactDetails; static;
    /// Sekmeyi kayıttaki JSON'la doldurur (yeni kayıtta boş metin).
    class procedure LoadTab(ATab: TfrmContactDetails; const ACommonsJson: string); static;
    /// AMirror alanlarını ana formda değiştirilemez yapar.
    class procedure Lock(AForm: TForm; const AMirror: array of TContactMirror); static;
  end;

implementation

uses
  uAppContext,
  uClientLog,
  uEntityLookups;

const
  C_ENTITY_COMMONS     = 'commons';
  C_TYPE_CONTACT_NAMES = 1193;   // Commons: Contact Names
  C_FIELD_LEVEL        = 'Level';
  C_LEVEL_STANDARD     = 1;      // her kartta gösterilen ünvanlar
  C_LOG_CONTACT_NAMES  = 'Contact names could not be loaded: ';

// Ünvan listesinin bağlantısı. AStandard True ise yalnızca her kartta gösterilen ünvanlar (Level = 1); False ise
// tümü (kayıtta bulunan diğer ünvanların adı için).
function ContactLookup(AStandard: Boolean): TEntityLookup;
begin
  Result              := Default(TEntityLookup);
  Result.TargetEntity := C_ENTITY_COMMONS;
  Result.TargetType   := C_TYPE_CONTACT_NAMES;
  if AStandard then
  begin
    Result.FilterField := C_FIELD_LEVEL;
    Result.FilterValue := C_LEVEL_STANDARD;
  end;
end;

// Önbellekteki ünvanlar, sunucunun sırasıyla (Commons: Group, Lines, Order). Liste okunamadıysa boş döner.
function ContactTitles(AStandard: Boolean): TArray<TContactTitle>;
var
  LIndex: Integer;
  LRows: TArray<TEntityLookupRow>;
  LTitle: TContactTitle;
begin
  Result := nil;
  if TEntityLookups.TryRows(ContactLookup(AStandard), LRows) then
  begin
    for LIndex := 0 to High(LRows) do
    begin
      // Her kartta gösterilen ünvanlardan pasif olanlar (Status <> 1) alınmaz; ad listesinde (AStandard False)
      // pasifler de durur: kayıtta dolu olan eski bir ünvanın adı yazılabilsin.
      if not AStandard or not LRows[LIndex].Passive then
      begin
        LTitle.ID   := LRows[LIndex].ID;
        LTitle.Name := LRows[LIndex].Name;
        Result      := Result + [LTitle];
      end;
    end;
  end;
end;

class procedure TContactDetails.Preload;
begin
  try
    TEntityLookups.Ensure(TAppContext.Client, ContactLookup(True));
    TEntityLookups.Ensure(TAppContext.Client, ContactLookup(False));
  except
    on E: Exception do
      TClientLog.Error(C_LOG_CONTACT_NAMES + E.Message);
  end;
end;

class function TContactDetails.Edit(AForm: TForm; ACommons: TEdit; const ASubtitle: string;
  const AMirror: array of TContactMirror): Boolean;
var
  LIndex: Integer;
  LJson: string;
  LValue: string;
begin
  // Liste önbellekten düşmüş olabilir (Commons'a kayıt yazıldıysa); o zaman burada yeniden okunur.
  Preload;
  LJson  := ACommons.Text;
  Result := TfrmContactDetails.Execute(LJson, ContactTitles(True), ContactTitles(False), ASubtitle);
  if Result then
  begin
    ACommons.Text := LJson;
    for LIndex := Low(AMirror) to High(AMirror) do
    begin
      if TfrmContactDetails.TryAddressValue(LJson, AMirror[LIndex].Group, AMirror[LIndex].Key, LValue) then
        (AForm.FindComponent(AMirror[LIndex].Control) as TEdit).Text := LValue;
    end;
  end;
end;

class function TContactDetails.CreateTab(AParent: TWinControl; AOnChange: TNotifyEvent): TfrmContactDetails;
begin
  Result := TfrmContactDetails.CreateEmbedded(AParent, AOnChange);
end;

class procedure TContactDetails.LoadTab(ATab: TfrmContactDetails; const ACommonsJson: string);
begin
  // Liste önbellekten düşmüş olabilir (Commons'a kayıt yazıldıysa); o zaman burada yeniden okunur.
  Preload;
  ATab.LoadJson(ACommonsJson, ContactTitles(True), ContactTitles(False));
end;

class procedure TContactDetails.Lock(AForm: TForm; const AMirror: array of TContactMirror);
var
  LIndex: Integer;
begin
  for LIndex := Low(AMirror) to High(AMirror) do
    (AForm.FindComponent(AMirror[LIndex].Control) as TEdit).ReadOnly := True;
end;

end.
