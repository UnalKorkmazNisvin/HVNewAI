unit fEntityEdit;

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
  uEntityLookups,
  fBaseEdit;

type
  /// Liste ekranının ek süzgeci: Field hem liste yordamının parametresi hem kayıttaki alandır; seçenekler alanın
  /// seçim bağlantısından (TEntityLookups) gelir.
  TListFilterField = record
    Field: string;
    CaptionID: Integer;
    Title: string;
    constructor Create(const AField: string; ACaptionID: Integer; const ATitle: string);
  end;

  /// Tanım tablolarının giriş formlarının ortak atası. Kayıt, sunucudaki genel "entities" uçlarıyla
  /// okunur, kaydedilir ve silinir; türetilen form yalnızca EntityName değerini verir ve alanlarını
  /// tasarımda yerleştirir.
  ///
  /// Alan bağlama: pnlContent içindeki denetimler adlarından bağlanır. Addaki üç harfli önek atılır,
  /// kalanı sunucudaki alan adıdır:
  ///   edt<Alan>  TEdit            metin              edtCode      -> Code
  ///   spn<Alan>  TRzSpinEdit      tam sayı           spnGroup     -> Group
  ///   txt<Alan>  TMemo            çok satırlı metin  txtBody      -> Body
  ///   num<Alan>  TEdit            ondalıklı sayı     numLatitude  -> Latitude   (virgül ya da nokta)
  ///   lkp<Alan>  TButtonedEdit    başka bir tanımın numarası   lkpUpperID -> UpperID
  ///              Numara denetimin Tag değerinde tutulur. Alan o kayıt türünde bir tanıma bağlıysa
  ///              (TEntityLookups) kutu seçili kaydın adını gösterir, solunda kaydın ikonu durur; sağdaki
  ///              düğme, çift tıklama ya da F4 arama ve seçme formunu açar (TfrmEntityPicker), Delete
  ///              seçimi kaldırır. Bağlı değilse düğmeler gizlenir ve alan düz numara alanıdır.
  ///              Bu denetimlerin Tag değeri CaptionID değildir; etiket metni lblField<Alan>'dan gelir.
  ///              lkpIconID ikon alanıdır: kutu ikonun adını, sol düğme ikonu gösterir; arama formu ikon
  ///              arama formudur (TfrmBaseEdit). Yeni kaydın varsayılan ikonu DFM'deki Tag değeridir.
  ///   chk<Alan>  TCheckBox        0 / 1              chkIsDefault -> IsDefault
  ///   dtp<Alan>  TDateTimePicker  tarih (yyyy-mm-dd) dtpDateFrom  -> DateFrom
  ///              ShowCheckbox açıksa ve kutu işaretli değilse tarih boş (null) gönderilir.
  /// Bu kurala uymayan denetimler (etiketler, başka önekler) bağlanmaz.
  ///
  /// Çok dilli metinler: edtNameEN, edtNameTR, edtHintEN, edtHintTR her zaman kullanılır.
  /// edtNameUser ve edtHintUser (etiketleri lblFieldNameUser, lblFieldHintUser) yalnızca kullanıcının dili
  /// İngilizce ya da Türkçe değilse görünür; değilse satır gizlenir ve altındaki alanlar yukarı alınır.
  ///
  /// Yeni kayıtta alanlar tasarımdaki değerleriyle açılır (varsayılanlar DFM'de verilir). Kayıt
  /// açılırken de önce bu değerler, ardından sunucudan gelenler yazılır; böylece sunucunun hiç
  /// göndermediği alanlar (ör. parola) her açılışta boş gelir.
  TfrmEntityEdit = class(TfrmBaseEdit)
  strict private
    FData: string;
    FDefaultJson: string;
    FPrepared: Boolean;
    FRecordID: Integer;
    /// Kaydın okunduğu andaki sürümü (Get...Item "RowVersion"; yordamın [Version] kolonu). Kaydederken geri
    /// gönderilir; kayıt arada başka bir kullanıcı tarafından değiştirildiyse sunucu 409 döner ve yazmaz.
    /// Tablonun item yordamı sürüm döndürmüyorsa boştur ve gönderilmez. Kayıttan sonra Reload ile tazelenir.
    FRowVersion: string;
    FSaveJson: string;
    FSavedID: Integer;
    FTitle: string;
    FTypeField: string;
    FTypeValue: Integer;
    /// Yeni kayıtta alanlara yazılacak başlangıç değerleri ({"Alan": değer, ...}); liste ekranındaki seçimlerden
    /// gelir (ör. seçili ürün, modül, operatör tipi). Boşsa yalnızca tasarımdaki varsayılanlar geçerlidir.
    FNewDefaultsJson: string;
    /// RefreshLookups arama alanlarının metnini yazarken True: OnChange bu sırada bir şey yapmaz.
    FLookupUpdating: Boolean;
    /// Alt şeritte Delete'in sağındaki "History" düğmesi (kodda kurulur; yalnızca düzenlemede görünür) ve
    /// arka planda okunan geçmiş yanıtı (Sql\078, POST entities/history).
    FHistoryButton: TButton;
    FHistoryJson: string;
    procedure ArrangeHistoryButton;
    procedure HistoryClick(Sender: TObject);
    procedure ApplyFixedType;
    function BoundField(AComponent: TComponent; out AFieldName: string): Boolean;
    function ControlsToJson: string;
    procedure HideUserLanguageRow;
    procedure JsonToControls(const AJson: string);
    function LookupField(AComponent: TComponent; out AFieldName: string): Boolean;
    procedure LookupButtonClick(Sender: TObject);
    procedure LookupKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure LookupSourceChange(Sender: TObject);
    procedure SetLookupValue(AEdit: TButtonedEdit; AID: Integer);
    procedure PrepareControls;
    procedure PrepareLookups;
    procedure PreloadLookups;
    procedure ShowTitle;
    function TypeFieldName: string;
  protected
    /// Sunucudaki tablo adı: 'system', 'commons', ...
    function EntityName: string; virtual; abstract;
    procedure FetchData; override;
    procedure LoadData; override;
    function ValidateData(out AMessage: string): Boolean; override;
    procedure CollectData; override;
    procedure SaveData; override;
    procedure AfterSave; override;
    procedure DeleteData; override;
    /// Formdaki kaydın türü: arama bağlantıları (TEntityLookups) bu değere göre seçilir. Varsayılan: tür
    /// alanındaki değer (spn<Tür>), o yoksa alt tanımın türü. Türü başka bir alanda duran form ezer
    /// (ör. Excursions: ürün tipi lkpCategoryID alanındadır).
    function RecordType: Integer; virtual;
    /// Arama alanlarının adını, ikonunu ve kipini (arama / düz numara) yeniden yazar. Türetilen form, kaydın
    /// türü değişince çağırır (bağlantılar türe göre değişiyorsa).
    procedure RefreshLookups;
    /// Kullanıcı bir arama alanında (lkp<Alan>) seçim yaptı ya da seçimi kaldırdı. ARow seçilen kayıttır;
    /// seçim kaldırıldıysa ya da kayıt listede yoksa ARow.ID = 0. Seçime bağlı başka alanı olan form ezer
    /// (ör. Users: dil seçilince dil kodu). Kayıt yüklenirken çağrılmaz.
    procedure LookupSelected(const AField: string; const ARow: TEntityLookupRow); virtual;
    /// Yeni kayıt açılırken, tasarımdaki varsayılanlar ve alt tanımın türü yazıldıktan sonra çağrılır.
    /// Türe göre değişen varsayılanı olan form ezer (ör. System: Category). Arama alanlarının (lkp<Alan>)
    /// varsayılanı Tag değerine yazılır; ad ve ikon bu çağrıdan sonra çizilir.
    procedure ApplyNewDefaults; virtual;
  public
    /// Kaydı bu sınıfın formunda açar. Form açıkken bir kayıt eklendi, değişti ya da silindiyse True döner.
    ///   AFormID    > 0 ise formun Tag değeri olur: alt tanımın kendi başlığı ve yetkisi kullanılır.
    ///   ATypeField / ATypeValue: alt tanımın tür alanı ve değeri (ör. 'CommonType', 1151). Verilirse
    ///   yeni kayıt bu türle açılır ve tür alanı (spn<ATypeField>) değiştirilemez.
    ///   ATitle: formun başlığı (alt tanımın adı). Boşsa başlık form listesinden Tag ile bulunur.
    class function EditRecord(ARecordID: Integer; AFormID: Integer = 0; const ATypeField: string = '';
      ATypeValue: Integer = 0; const ATitle: string = ''): Boolean;
    ///   ADefaultsJson: yeni kayıtta alanlara yazılacak başlangıç değerleri ({"Product": 10118, ...}); alan
    ///   adları kayıttaki adlardır. Formdaki New düğmesiyle açılan sonraki yeni kayıtlarda da uygulanır.
    class function NewRecord(AFormID: Integer = 0; const ATypeField: string = '';
      ATypeValue: Integer = 0; const ATitle: string = ''; const ADefaultsJson: string = ''): Boolean;
    /// True: modülün listesinde (TfrmEntityList) kayıt pencere olarak değil, listenin sağında açılır.
    /// Varsayılan False; isteyen form ezer (ör. Operators).
    class function OpensBesideList: Boolean; virtual;
    /// Kaydın listesindeki ek süzgeçler (web: recordLayouts.ts filterFields). Boş değilse durum süzgeci de görünür
    /// ve liste aktif kayıtlarla açılır. Varsayılan boş; isteyen form ezer (ör. Hotels).
    class function ListFilters: TArray<TListFilterField>; virtual;
    /// Formu AParent içine gömülü oluşturur (formun sahibi AParent'tır); parametreler EditRecord ile aynıdır.
    /// Kayıt ShowRecord ya da ShowNew ile yüklenir.
    class function CreateBeside(AParent: TWinControl; AFormID: Integer; const ATypeField: string;
      ATypeValue: Integer; const ATitle: string): TfrmEntityEdit;
    procedure ShowRecord(ARecordID: Integer);
    procedure ShowNew(const ADefaultsJson: string);
    /// Açık kaydın numarası; yeni kayıt kaydedilene kadar 0 (EditRecord / ShowRecord ile açılan formda).
    property RecordID: Integer read FRecordID;
  end;

  TfrmEntityEditClass = class of TfrmEntityEdit;

implementation

{$R *.dfm}

uses
  System.Generics.Collections,
  System.JSON,
  Vcl.ComCtrls,
  RzSpnEdt,
  fEntityPicker,
  uAppContext,
  uAppTheme,
  uClientLog,
  uEntityDefs,
  uIconLibrary,
  uJsonHelper,
  uLanguageTexts,
  uLocalizer,
  fRecordHistory;

const
  C_PREFIX_LENGTH = 3;
  C_PREFIX_TEXT   = 'edt';
  C_PREFIX_MEMO   = 'txt';
  C_PREFIX_NUMBER = 'spn';
  C_PREFIX_DECIMAL = 'num';
  C_PREFIX_CHECK  = 'chk';
  C_PREFIX_DATE   = 'dtp';
  C_PREFIX_LOOKUP = 'lkp';
  C_FIELD_ICON_ID = 'IconID';
  C_HISTORY_BUTTON_NAME = 'btnHistory';
  C_HISTORY_TITLE_FORMAT = '%s - %s';
  C_LOOKUP_HINT_FORMAT = '%d - %s';

  // Arama ve seçme alanları (lkp<Alan>)
  C_FIELD_LABEL_PREFIX  = 'lblField';    // alanın başlık etiketi: lblField<Alan>
  C_LOOKUP_ICON_NAME    = 'magnifying_glass';
  C_LOOKUP_ICON_SIZE    = 16;            // TIconLibrary.ImageList boyutu (paylaşılan liste)
  C_LOOKUP_MAX_LENGTH   = 9;             // düz numara alanında yazılabilecek basamak sayısı

  C_FIELD_LANGUAGE = 'Language';
  C_FIELD_ITEM     = 'item';
  C_FIELD_NAMES_JSON = 'NamesJson';
  C_FIELD_HINTS_JSON = 'HintsJson';
  C_FIELD_ROW_VERSION = 'RowVersion';

  C_CONTROL_NAME_EN    = 'edtNameEN';
  C_CONTROL_NAME_USER  = 'edtNameUser';
  C_CONTROL_HINT_USER  = 'edtHintUser';
  C_LABEL_NAME_USER    = 'lblFieldNameUser';
  C_LABEL_HINT_USER    = 'lblFieldHintUser';

  C_LANGUAGE_EN  = 'EN';
  C_LANGUAGE_TR  = 'TR';
  C_ROW_HEIGHT   = 56;   // etiket + alan; gen_form.py ile aynı
  C_FORMAT_DATE  = 'yyyy-mm-dd';
  C_FORMAT_DECIMAL = '0.#########';
  C_DATE_LENGTH  = 10;
  // TDateTimePicker 1900-01-01'den önceki tarihte ECommonCalendarError verir. Daha eski tarih
  // (ör. veritabanındaki 0001-01-01 ya da 1899-12-30) "tarih yok" sayılır.
  C_MIN_YEAR     = 1900;

class function TfrmEntityEdit.EditRecord(ARecordID: Integer; AFormID: Integer; const ATypeField: string;
  ATypeValue: Integer; const ATitle: string): Boolean;
var
  LForm: TfrmEntityEdit;
begin
  LForm := Create(nil);
  try
    LForm.FRecordID  := ARecordID;
    LForm.FTypeField := ATypeField;
    LForm.FTypeValue := ATypeValue;
    LForm.FTitle     := ATitle;
    // Tag = FormID: başlık (ShowTitle) ve yetki (TfrmBaseEdit) kayıt yüklenirken bu değerden okunur.
    if AFormID > 0 then
      LForm.Tag := AFormID;
    Result := LForm.Execute(emEdit);
  finally
    LForm.Free;
  end;
end;

class function TfrmEntityEdit.NewRecord(AFormID: Integer; const ATypeField: string;
  ATypeValue: Integer; const ATitle: string; const ADefaultsJson: string): Boolean;
var
  LForm: TfrmEntityEdit;
begin
  LForm := Create(nil);
  try
    LForm.FTypeField := ATypeField;
    LForm.FTypeValue := ATypeValue;
    LForm.FTitle     := ATitle;
    LForm.FNewDefaultsJson := ADefaultsJson;
    if AFormID > 0 then
      LForm.Tag := AFormID;
    Result := LForm.Execute(emNew);
  finally
    LForm.Free;
  end;
end;

class function TfrmEntityEdit.OpensBesideList: Boolean;
begin
  Result := False;
end;

class function TfrmEntityEdit.ListFilters: TArray<TListFilterField>;
begin
  Result := nil;
end;

constructor TListFilterField.Create(const AField: string; ACaptionID: Integer; const ATitle: string);
begin
  Field     := AField;
  CaptionID := ACaptionID;
  Title     := ATitle;
end;

class function TfrmEntityEdit.CreateBeside(AParent: TWinControl; AFormID: Integer; const ATypeField: string;
  ATypeValue: Integer; const ATitle: string): TfrmEntityEdit;
begin
  Result := Create(AParent);
  try
    Result.FTypeField := ATypeField;
    Result.FTypeValue := ATypeValue;
    Result.FTitle     := ATitle;
    if AFormID > 0 then
      Result.Tag := AFormID;
    Result.EmbedIn(AParent);
  except
    Result.Free;
    raise;
  end;
end;

// Kayıt okunana kadar (ya da okunamazsa) başlıkta önceki kaydın adı kalmasın diye başlık hemen yazılır.
procedure TfrmEntityEdit.ShowRecord(ARecordID: Integer);
begin
  if Busy then
    Exit;
  FRecordID := ARecordID;
  SetTitle(FTitle, Format(TLocalizer.Text('EntityEdit.RecordNo', 'Record %d'), [FRecordID]));
  OpenEmbedded(emEdit);
end;

procedure TfrmEntityEdit.ShowNew(const ADefaultsJson: string);
begin
  if Busy then
    Exit;
  FRecordID        := 0;
  FNewDefaultsJson := ADefaultsJson;
  OpenEmbedded(emNew);
end;

// Alt tanımda tür sabittir: yeni kayıt o türle açılır ve tür alanı kapatılır.
procedure TfrmEntityEdit.ApplyFixedType;
var
  LControl: TComponent;
begin
  if (FTypeField = '') or (FTypeValue <= 0) then
    Exit;
  LControl := FindComponent(C_PREFIX_NUMBER + FTypeField);
  if LControl is TRzSpinEdit then
  begin
    if Mode = emNew then
      TRzSpinEdit(LControl).Value := FTypeValue;
    TRzSpinEdit(LControl).Enabled := False;
  end;
end;

function TfrmEntityEdit.BoundField(AComponent: TComponent; out AFieldName: string): Boolean;
var
  LPrefix: string;
begin
  AFieldName := '';
  Result     := False;
  if not (AComponent is TWinControl) or (Length(AComponent.Name) <= C_PREFIX_LENGTH) or
    not pnlContent.ContainsControl(TWinControl(AComponent)) then
    Exit;
  LPrefix := Copy(AComponent.Name, 1, C_PREFIX_LENGTH);
  Result  := (LPrefix = C_PREFIX_TEXT) or (LPrefix = C_PREFIX_MEMO) or (LPrefix = C_PREFIX_NUMBER) or
    (LPrefix = C_PREFIX_DECIMAL) or
    (LPrefix = C_PREFIX_CHECK) or (LPrefix = C_PREFIX_DATE) or (LPrefix = C_PREFIX_LOOKUP);
  if Result then
    AFieldName := Copy(AComponent.Name, C_PREFIX_LENGTH + 1, MaxInt);
end;

function IsDecimalField(AComponent: TComponent): Boolean;
begin
  Result := (AComponent is TCustomEdit) and (Copy(AComponent.Name, 1, C_PREFIX_LENGTH) = C_PREFIX_DECIMAL);
end;

function IsLookupControl(AComponent: TComponent): Boolean;
begin
  Result := (AComponent is TButtonedEdit) and (Copy(AComponent.Name, 1, C_PREFIX_LENGTH) = C_PREFIX_LOOKUP);
end;

// Arama ve seçme alanındaki numara: denetimin Tag değeri (metin kaydın adıdır).
function LookupValue(AComponent: TComponent): Integer;
begin
  Result := Integer(TButtonedEdit(AComponent).Tag);
end;

// Ondalık ayırıcı olarak virgül de nokta da kabul edilir; boş metin 0 sayılır.
function TryParseDecimal(const AText: string; out AValue: Double): Boolean;
var
  LText: string;
begin
  AValue := 0;
  LText  := StringReplace(Trim(AText), ',', '.', [rfReplaceAll]);
  Result := (LText = '') or TryStrToFloat(LText, AValue, TFormatSettings.Invariant);
end;

// Alanlardaki değerleri {"Alan": değer, ...} JSON'una çevirir. Kullanıcının dili de eklenir:
// sunucu hangi dilin metinlerinin gönderildiğini buradan bilir.
function TfrmEntityEdit.ControlsToJson: string;
var
  LComponent: TComponent;
  LField: string;
  LIndex: Integer;
  LDecimal: Double;
  LJson: TJSONObject;
  LNumber: Extended;
begin
  LJson := TJSONObject.Create;
  try
    LJson.AddPair(C_FIELD_LANGUAGE, TLocalizer.Language);
    for LIndex := 0 to ComponentCount - 1 do
    begin
      LComponent := Components[LIndex];
      if BoundField(LComponent, LField) then
      begin
        if LComponent is TRzSpinEdit then
        begin
          LNumber := TRzSpinEdit(LComponent).Value;
          if Frac(LNumber) = 0 then
            LJson.AddPair(LField, TJSONNumber.Create(Int64(Round(LNumber))))
          else
            LJson.AddPair(LField, TJSONNumber.Create(Double(LNumber)));
        end
        else if IsLookupControl(LComponent) then
          LJson.AddPair(LField, TJSONNumber.Create(LookupValue(LComponent)))
        else if LComponent is TCustomCheckBox then
          LJson.AddPair(LField, TJSONBool.Create(TCheckBox(LComponent).Checked))
        else if LComponent is TDateTimePicker then
        begin
          if TDateTimePicker(LComponent).ShowCheckbox and not TDateTimePicker(LComponent).Checked then
            LJson.AddPair(LField, TJSONNull.Create)
          else
            LJson.AddPair(LField, FormatDateTime(C_FORMAT_DATE, TDateTimePicker(LComponent).Date));
        end
        else if IsDecimalField(LComponent) then
        begin
          // Geçersiz metin ValidateData'da yakalanır; buraya gelen değer sayıdır.
          TryParseDecimal(TCustomEdit(LComponent).Text, LDecimal);
          LJson.AddPair(LField, TJSONNumber.Create(LDecimal));
        end
        else if LComponent is TCustomEdit then
          LJson.AddPair(LField, Trim(TCustomEdit(LComponent).Text));
      end;
    end;
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

function JsonToNumber(AValue: TJSONValue): Extended;
begin
  if AValue is TJSONNumber then
    Result := TJSONNumber(AValue).AsDouble
  else if AValue is TJSONBool then
    Result := Ord(TJSONBool(AValue).AsBoolean)
  else
    Result := 0;
end;

// JSON'daki tarihi (yyyy-mm-dd...) okur. Değer boşsa, tarih değilse ya da tarih denetiminin
// gösterebileceğinden eskiyse (C_MIN_YEAR) False döner: alan "tarih yok" olarak gösterilir.
function TryJsonToDate(AValue: TJSONValue; out ADate: TDateTime): Boolean;
var
  LDay: Integer;
  LMonth: Integer;
  LText: string;
  LYear: Integer;
begin
  ADate  := 0;
  Result := False;
  if (AValue = nil) or (AValue is TJSONNull) then
    Exit;
  LText  := AValue.Value;
  Result := (Length(LText) >= C_DATE_LENGTH) and TryStrToInt(Copy(LText, 1, 4), LYear) and
    TryStrToInt(Copy(LText, 6, 2), LMonth) and TryStrToInt(Copy(LText, 9, 2), LDay) and
    (LYear >= C_MIN_YEAR) and TryEncodeDate(LYear, LMonth, LDay, ADate);
end;

// JSON'daki değerleri alanlara yazar. JSON'da karşılığı olmayan alana dokunulmaz.
// Kök nesne {"item": {...}} biçimindeyse içteki nesne kullanılır.
procedure TfrmEntityEdit.JsonToControls(const AJson: string);
var
  LComponent: TComponent;
  LDate: TDateTime;
  LHasDate: Boolean;
  LField: string;
  LIndex: Integer;
  LJson: TJSONValue;
  LRoot: TJSONObject;
  LValue: TJSONValue;
begin
  LJson := TJSONObject.ParseJSONValue(AJson);
  try
    if not (LJson is TJSONObject) then
      raise EArgumentException.Create('Unexpected response from the server');
    LRoot := TJSONObject(LJson);
    if TJsonHelper.Find(LRoot, C_FIELD_ITEM) is TJSONObject then
      LRoot := TJSONObject(TJsonHelper.Find(LRoot, C_FIELD_ITEM));
    for LIndex := 0 to ComponentCount - 1 do
    begin
      LComponent := Components[LIndex];
      if BoundField(LComponent, LField) then
      begin
        LValue := TJsonHelper.Find(LRoot, LField);
        if LValue <> nil then
        begin
          if LComponent is TRzSpinEdit then
            TRzSpinEdit(LComponent).Value := JsonToNumber(LValue)
          else if IsLookupControl(LComponent) then
            // Yalnızca numara yazılır; ad ve ikon LoadData sonundaki RefreshLookups ile gelir.
            TButtonedEdit(LComponent).Tag := Round(JsonToNumber(LValue))
          else if LComponent is TCustomCheckBox then
            TCheckBox(LComponent).Checked := JsonToNumber(LValue) <> 0
          else if LComponent is TDateTimePicker then
          begin
            // Geçerli tarih yoksa (boş ya da C_MIN_YEAR'dan eski) denetime tarih yazılmaz: onay kutusu
            // varsa işareti kaldırılır (kaydederken null gider), yoksa denetim tasarımdaki tarihinde kalır.
            // Önce tarih, sonra onay kutusu: kutu işaretlenirken denetim elindeki tarihi yeniden yazar.
            LHasDate := TryJsonToDate(LValue, LDate);
            if LHasDate then
              TDateTimePicker(LComponent).DateTime := LDate;
            if TDateTimePicker(LComponent).ShowCheckbox then
              TDateTimePicker(LComponent).Checked := LHasDate;
          end
          else if IsDecimalField(LComponent) then
            TCustomEdit(LComponent).Text := FormatFloat(C_FORMAT_DECIMAL, JsonToNumber(LValue),
              TFormatSettings.Invariant)
          else if LComponent is TCustomEdit then
          begin
            if LValue is TJSONNull then
              TCustomEdit(LComponent).Text := ''
            else if LComponent is TCustomMemo then
              // Çok satırlı metin: satır sonları (yalnızca LF ile gelmiş olabilir) denetimin beklediği CRLF olur.
              TCustomEdit(LComponent).Text := AdjustLineBreaks(LValue.Value, tlbsCRLF)
            else
              TCustomEdit(LComponent).Text := LValue.Value;
          end;
        end;
      end;
    end;
  finally
    LJson.Free;
  end;
end;

// Kullanıcının dili İngilizce ya da Türkçe ise üçüncü dil satırı gizlenir ve altındaki
// denetimler bir satır yukarı alınır.
procedure TfrmEntityEdit.HideUserLanguageRow;
var
  LControl: TControl;
  LIndex: Integer;
  LLabel: TComponent;
  LNameUser: TComponent;
  LParent: TWinControl;
  LRowTop: Integer;
begin
  LNameUser := FindComponent(C_CONTROL_NAME_USER);
  if not (LNameUser is TControl) or
    not (SameText(TLocalizer.Language, C_LANGUAGE_EN) or SameText(TLocalizer.Language, C_LANGUAGE_TR)) then
    Exit;
  LRowTop := TControl(LNameUser).Top;
  TControl(LNameUser).Visible := False;
  if FindComponent(C_CONTROL_HINT_USER) is TControl then
    TControl(FindComponent(C_CONTROL_HINT_USER)).Visible := False;
  LLabel := FindComponent(C_LABEL_NAME_USER);
  if LLabel is TControl then
    TControl(LLabel).Visible := False;
  LLabel := FindComponent(C_LABEL_HINT_USER);
  if LLabel is TControl then
    TControl(LLabel).Visible := False;
  // Satırın altındaki alanlar yukarı çekilir: aynı kap içindekiler (sekmeli formda alanın sayfası). Form,
  // alanlar doğrudan pnlContent içindeyse ya da TfrmBaseEdit'in oluşturduğu (pnlContent'e yaslı) sayfa
  // denetimindeyse kısalır; tasarımı sekmeli olan formda (sabit boyutlu sayfalar) yükseklik değişmez.
  LParent := TControl(LNameUser).Parent;
  for LIndex := 0 to LParent.ControlCount - 1 do
  begin
    LControl := LParent.Controls[LIndex];
    if LControl.Visible and (LControl.Top > LRowTop) then
      LControl.Top := LControl.Top - C_ROW_HEIGHT;
  end;
  if (LParent = pnlContent) or
    ((LParent.Parent is TPageControl) and (TPageControl(LParent.Parent).Align = alClient)) then
    ClientHeight := ClientHeight - C_ROW_HEIGHT;
end;

// İlk yüklemede bir kez çalışır: tasarımdaki değerler yeni kayıt varsayılanı olarak saklanır,
// sayı alanları klavyeden girişe ve sınır denetimine açılır, dil satırı ayarlanır.
procedure TfrmEntityEdit.PrepareControls;
var
  LIndex: Integer;
begin
  if FPrepared then
    Exit;
  FPrepared    := True;
  FDefaultJson := ControlsToJson;
  for LIndex := 0 to ComponentCount - 1 do
  begin
    if Components[LIndex] is TRzSpinEdit then
    begin
      TRzSpinEdit(Components[LIndex]).CheckRange   := True;
      TRzSpinEdit(Components[LIndex]).AllowKeyEdit := True;
    end
    else if Components[LIndex] is TDateTimePicker then
      // Kullanıcı da denetimin kabul etmediği kadar eski bir tarih seçemez.
      TDateTimePicker(Components[LIndex]).MinDate := EncodeDate(C_MIN_YEAR, 1, 1);
  end;
  PrepareLookups;
  HideUserLanguageRow;
end;

function TfrmEntityEdit.LookupField(AComponent: TComponent; out AFieldName: string): Boolean;
begin
  // İkon alanı (lkpIconID) da numarasını Tag'de taşır ama arama formu ve gösterimi TfrmBaseEdit'tedir.
  Result := IsLookupControl(AComponent) and BoundField(AComponent, AFieldName) and
    not SameText(AFieldName, C_FIELD_ICON_ID);
end;

// Kaydın tür alanının adı: alt tanımdan açıldıysa verilen ad, değilse tablonun tanımındaki tür alanı.
function TfrmEntityEdit.TypeFieldName: string;
var
  LDef: TEntityDef;
begin
  Result := FTypeField;
  if (Result = '') and TEntityDefs.TryTableDef(EntityName, LDef) then
    Result := LDef.TypeFilter;
end;

// Formdaki kaydın türü (tür alanındaki değer); tür alanı yoksa alt tanımın türü.
function TfrmEntityEdit.RecordType: Integer;
var
  LControl: TComponent;
begin
  Result   := FTypeValue;
  LControl := FindComponent(C_PREFIX_NUMBER + TypeFieldName);
  if LControl is TRzSpinEdit then
    Result := Round(TRzSpinEdit(LControl).Value);
end;

// Arama ve seçme alanlarını hazırlar: sağda arama düğmesi, solda seçili kaydın ikonu, çift tıklama ve
// klavye (F4 arama formunu açar, Delete seçimi kaldırır). Kaydın numarası denetimin Tag değerindedir.
procedure TfrmEntityEdit.PrepareLookups;
var
  LControl: TComponent;
  LEdit: TButtonedEdit;
  LField: string;
  LIndex: Integer;
begin
  for LIndex := 0 to ComponentCount - 1 do
  begin
    if LookupField(Components[LIndex], LField) then
    begin
      LEdit := TButtonedEdit(Components[LIndex]);
      try
        LEdit.Images := TIconLibrary.ImageList(C_LOOKUP_ICON_SIZE);
        LEdit.RightButton.ImageIndex := TIconLibrary.IndexOf(C_LOOKUP_ICON_NAME);
      except
        // İkon paketi yüklenemezse düğmeler çizilmez; çift tıklama ve F4 yine çalışır.
        on E: Exception do
          TClientLog.Error('Lookup icons could not be loaded: ' + E.Message);
      end;
      LEdit.LeftButton.Visible  := False;
      LEdit.RightButton.Visible := False;
      LEdit.OnRightButtonClick  := LookupButtonClick;
      LEdit.OnLeftButtonClick   := LookupButtonClick;
      LEdit.OnDblClick          := LookupButtonClick;
      LEdit.OnKeyDown           := LookupKeyDown;
      LEdit.OnChange            := LookupSourceChange;
    end;
  end;
  // Tür değişince alanların bağlı olduğu tanımlar da değişir.
  LControl := FindComponent(C_PREFIX_NUMBER + TypeFieldName);
  if LControl is TRzSpinEdit then
    TRzSpinEdit(LControl).OnChange := LookupSourceChange;
end;

// Kayıtlı değerin satırı. Bağlantı süzgeçliyse ve değer süzgecin dışındaysa (ör. zinciri kendisi olan otel) ad,
// aynı tablonun süzgeçsiz listesi başka bir alan için okunmuşsa oradan bulunur; seçme listesi süzgeçli kalır.
function TryLookupRow(const ALookup: TEntityLookup; AID: Integer; out ARow: TEntityLookupRow): Boolean;
var
  LLookup: TEntityLookup;
begin
  Result := TEntityLookups.TryRow(ALookup, AID, ARow);
  if Result or (ALookup.FilterField = '') then
    Exit;
  LLookup             := ALookup;
  LLookup.FilterField := '';
  LLookup.FilterValue := 0;
  Result              := TEntityLookups.TryRow(LLookup, AID, ARow);
end;

// Her arama alanını Tag değerindeki numaraya göre yeniden yazar.
//   Alan kaydın türünde bir tanıma bağlıysa: kutu salt okunurdur ve kaydın adını gösterir, solda kaydın
//   ikonu, sağda arama düğmesi durur. Ad önbellekten okunur (PreloadLookups ya da seçme formu doldurur);
//   önbellekte yoksa numara yazılır.
//   Bağlı değilse: düz numara alanıdır; numara elle yazılır ve Tag değerine alınır.
procedure TfrmEntityEdit.RefreshLookups;
var
  LEdit: TButtonedEdit;
  LField: string;
  LHasLookup: Boolean;
  LIconID: Integer;
  LIndex: Integer;
  LLookup: TEntityLookup;
  LRow: TEntityLookupRow;
  LText: string;
  LType: Integer;
begin
  LType := RecordType;
  FLookupUpdating := True;
  try
    for LIndex := 0 to ComponentCount - 1 do
    begin
      if LookupField(Components[LIndex], LField) then
      begin
        LEdit      := TButtonedEdit(Components[LIndex]);
        LHasLookup := TEntityLookups.TryFind(EntityName, LField, LType, LLookup);
        LIconID    := 0;
        LText      := '';
        if LEdit.Tag > 0 then
          LText := IntToStr(LEdit.Tag);
        if LHasLookup and (LEdit.Tag > 0) and TryLookupRow(LLookup, Integer(LEdit.Tag), LRow) then
        begin
          LIconID := LRow.IconID;
          if LRow.Name <> '' then
            LText := LRow.Name;
        end;
        LEdit.NumbersOnly := not LHasLookup;
        LEdit.ReadOnly    := LHasLookup;
        if LHasLookup then
          LEdit.MaxLength := 0
        else
          LEdit.MaxLength := C_LOOKUP_MAX_LENGTH;
        LEdit.RightButton.Visible := LHasLookup;
        LEdit.LeftButton.ImageIndex := LIconID;
        LEdit.LeftButton.Visible  := LHasLookup and (LIconID > 0);
        if LEdit.Text <> LText then
          LEdit.Text := LText;
        // Numara kutuda görünmediği için ipucunda gösterilir.
        LEdit.Hint     := Format(C_LOOKUP_HINT_FORMAT, [Integer(LEdit.Tag), LText]);
        LEdit.ShowHint := LHasLookup and (LEdit.Tag > 0);
      end;
    end;
  finally
    FLookupUpdating := False;
  end;
end;

// Arama alanının ya da tür alanının değeri değişti. Alanların metni RefreshLookups içinde yazılırken
// (FLookupUpdating) bir şey yapılmaz; düz numara alanında yazılan numara Tag değerine alınır.
procedure TfrmEntityEdit.LookupSourceChange(Sender: TObject);
begin
  if FLookupUpdating then
    Exit;
  if (Sender is TComponent) and IsLookupControl(TComponent(Sender)) then
  begin
    if not TButtonedEdit(Sender).ReadOnly then
      TButtonedEdit(Sender).Tag := StrToIntDef(Trim(TButtonedEdit(Sender).Text), 0);
    ControlChanged(Sender);
  end
  else
  begin
    ControlChanged(Sender);
    RefreshLookups;
  end;
end;

// Alanın numarasını değiştirir (seçme formundan ya da Delete ile) ve formu değişmiş sayar.
procedure TfrmEntityEdit.SetLookupValue(AEdit: TButtonedEdit; AID: Integer);
var
  LChanged: Boolean;
  LField: string;
  LLookup: TEntityLookup;
  LRow: TEntityLookupRow;
begin
  LChanged := AEdit.Tag <> AID;
  if LChanged then
  begin
    AEdit.Tag := AID;
    ControlChanged(AEdit);
  end;
  // Numara değişmese de liste yeni okunmuş olabilir: ad ve ikon yeniden yazılır.
  RefreshLookups;
  if LChanged and LookupField(AEdit, LField) then
  begin
    LRow := Default(TEntityLookupRow);
    if (AID > 0) and TEntityLookups.TryFind(EntityName, LField, RecordType, LLookup) then
      TEntityLookups.TryRow(LLookup, AID, LRow);
    LookupSelected(LField, LRow);
  end;
end;

procedure TfrmEntityEdit.LookupSelected(const AField: string; const ARow: TEntityLookupRow);
begin
  // Türetilen form, seçime bağlı alanlarını burada günceller.
end;

// Arama düğmesi, ikon ya da çift tıklama: alan bir tanıma bağlıysa arama ve seçme formunu açar.
procedure TfrmEntityEdit.LookupButtonClick(Sender: TObject);
var
  LCaption: TComponent;
  LEdit: TButtonedEdit;
  LField: string;
  LID: Integer;
  LLookup: TEntityLookup;
  LTitle: string;
begin
  if not (Sender is TComponent) or not LookupField(TComponent(Sender), LField) then
    Exit;
  LEdit := TButtonedEdit(Sender);
  if not LEdit.Enabled or not TEntityLookups.TryFind(EntityName, LField, RecordType, LLookup) then
    Exit;
  LTitle   := LField;
  LCaption := FindComponent(C_FIELD_LABEL_PREFIX + LField);
  if LCaption is TLabel then
    LTitle := TLabel(LCaption).Caption;
  LID := Integer(LEdit.Tag);
  if TfrmEntityPicker.Execute(LLookup, LTitle, LID) then
    SetLookupValue(LEdit, LID)
  else
    RefreshLookups;
end;

// F4 arama formunu açar; Delete, tanıma bağlı (salt okunur) alanda seçimi kaldırır.
procedure TfrmEntityEdit.LookupKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if not (Sender is TButtonedEdit) or (Shift <> []) then
    Exit;
  if Key = VK_F4 then
  begin
    Key := 0;
    LookupButtonClick(Sender);
  end
  else if (Key = VK_DELETE) and TButtonedEdit(Sender).ReadOnly then
  begin
    Key := 0;
    SetLookupValue(TButtonedEdit(Sender), 0);
  end;
end;

// Arka plan thread'inde çalışır: kaydın türünde geçerli bağlantıların listelerini önbelleğe alır.
// Arayüze dokunmaz; bir liste okunamazsa o alanın adı boş kalır.
procedure TfrmEntityEdit.PreloadLookups;
var
  LJson: TJSONValue;
  LLookup: TEntityLookup;
  LRoot: TJSONObject;
  LType: Integer;
begin
  LType := FTypeValue;
  if (Mode = emEdit) and (TypeFieldName <> '') then
  begin
    LJson := TJSONObject.ParseJSONValue(FData);
    try
      if LJson is TJSONObject then
      begin
        LRoot := TJSONObject(LJson);
        if TJsonHelper.Find(LRoot, C_FIELD_ITEM) is TJSONObject then
          LRoot := TJSONObject(TJsonHelper.Find(LRoot, C_FIELD_ITEM));
        LType := TJsonHelper.Int(LRoot, TypeFieldName, FTypeValue);
      end;
    finally
      LJson.Free;
    end;
  end;
  for LLookup in TEntityLookups.ForEntity(EntityName, LType) do
  begin
    try
      TEntityLookups.Ensure(TAppContext.Client, LLookup);
    except
      on E: Exception do
        TClientLog.Error(Format('Lookup list %s/%d could not be loaded: %s',
          [LLookup.TargetEntity, LLookup.TargetType, E.Message]));
    end;
  end;
end;

// Başlık form listesinden gelir (Tag = FormID); kayda özel bilgi alt başlığa yazılır. Listenin yanındaki formda
// tanımın adı zaten listenin başlığındadır: başlığa kaydın adı yazılır.
procedure TfrmEntityEdit.ShowTitle;
var
  LName: string;
  LSubtitle: string;
begin
  LName := '';
  if Embedded and (Mode = emEdit) and (FindComponent(C_CONTROL_NAME_EN) is TCustomEdit) then
    LName := Trim(TCustomEdit(FindComponent(C_CONTROL_NAME_EN)).Text);
  if Mode = emNew then
    LSubtitle := TLocalizer.Text('EntityEdit.NewRecord', 'New record')
  else
    LSubtitle := Format(TLocalizer.Text('EntityEdit.RecordNo', 'Record %d'), [FRecordID]);
  if LName <> '' then
    SetTitle(LName, LSubtitle)
  else if FTitle <> '' then
    SetTitle(FTitle, LSubtitle)
  else
    SetTitle(TLocalizer.FormTitle(Integer(Tag), Caption), LSubtitle);
end;

// Arka plan thread'inde çalışır.
procedure TfrmEntityEdit.FetchData;
begin
  FData := '';
  if Mode = emEdit then
    FData := TAppContext.Client.EntityItem(EntityName, FRecordID, TLocalizer.Language);
  PreloadLookups;
end;

// Kayıt yanıtındaki ({"item":{...}}) sürüm değerini metin olarak döndürür (bigint; Double'a çevrilmez).
// Alan yoksa ya da sayı değilse boş döner.
function ReadRowVersion(const AJson: string): string;
var
  LJson: TJSONValue;
  LRoot: TJSONObject;
  LValue: TJSONValue;
begin
  Result := '';
  LJson  := TJSONObject.ParseJSONValue(AJson);
  try
    if LJson is TJSONObject then
    begin
      LRoot := TJSONObject(LJson);
      if TJsonHelper.Find(LRoot, C_FIELD_ITEM) is TJSONObject then
        LRoot := TJSONObject(TJsonHelper.Find(LRoot, C_FIELD_ITEM));
      LValue := TJsonHelper.Find(LRoot, C_FIELD_ROW_VERSION);
      if LValue is TJSONNumber then
        Result := LValue.Value;
    end;
  finally
    LJson.Free;
  end;
end;

procedure TfrmEntityEdit.LoadData;
var
  LHints: string;
  LNames: string;
begin
  PrepareControls;
  FRowVersion := '';
  if Mode = emEdit then
    FRowVersion := ReadRowVersion(FData);
  // Dil detayları için kayıttaki tüm dillerin metinleri; yeni kayıtta boş.
  LNames := '';
  LHints := '';
  if Mode = emEdit then
    TLanguageTexts.ReadSource(FData, LNames, LHints);
  SetLanguageSource(LNames, LHints);
  // Önce tasarımdaki değerler, ardından (düzenlemede) kaydın değerleri yazılır.
  JsonToControls(FDefaultJson);
  if Mode = emEdit then
    JsonToControls(FData)
  else if FNewDefaultsJson <> '' then
    // Liste ekranındaki seçimler (ürün, modül, tip ...): yalnızca JSON'da bulunan alanlar yazılır.
    JsonToControls(FNewDefaultsJson);
  ApplyFixedType;
  if Mode = emNew then
    ApplyNewDefaults;
  RefreshLookups;
  ShowTitle;
  ArrangeHistoryButton;
end;

// Düğme ilk yüklemede kurulur; yeri her yüklemede Delete'e göre yeniden hesaplanır (alt şerit düğmeleri form
// genişledikten sonra yerleşir). Yeni kayıtta geçmiş yoktur, düğme gizlenir.
procedure TfrmEntityEdit.ArrangeHistoryButton;
var
  LGap: Integer;
begin
  if FHistoryButton = nil then
  begin
    FHistoryButton := TButton.Create(Self);
    FHistoryButton.Name    := C_HISTORY_BUTTON_NAME;
    FHistoryButton.Parent  := pnlFooter;
    FHistoryButton.Caption := TLocalizer.Text('EntityEdit.History', 'History');
    FHistoryButton.OnClick := HistoryClick;
  end;
  LGap := btnSave.Left - btnNew.Left - btnNew.Width;
  FHistoryButton.SetBounds(btnDelete.Left + btnDelete.Width + LGap, btnDelete.Top, btnDelete.Width,
    btnDelete.Height);
  FHistoryButton.TabOrder := btnDelete.TabOrder + 1;
  FHistoryButton.Visible  := (Mode = emEdit) and (FRecordID > 0);
end;

procedure TfrmEntityEdit.HistoryClick(Sender: TObject);
var
  LEntity: string;
  LLanguage: string;
  LRecordID: Integer;
begin
  // Form meşgulken (kaydetme, yükleme) içerik kapalıdır; o sırada geçmiş açılmaz.
  if not pnlContent.Enabled or (FRecordID <= 0) then
    Exit;
  LEntity   := EntityName;
  LLanguage := TLocalizer.Language;
  LRecordID := FRecordID;
  FHistoryJson := '';
  RunInBackground(
    procedure
    begin
      FHistoryJson := TAppContext.Client.EntityHistory(LEntity, LRecordID, LLanguage);
    end,
    procedure
    begin
      TfrmRecordHistory.ShowHistory(Self, Format(C_HISTORY_TITLE_FORMAT,
        [lblTitle.Caption, TLocalizer.Text('EntityEdit.History', 'History')]), FHistoryJson);
    end);
end;

procedure TfrmEntityEdit.ApplyNewDefaults;
begin
  // Türetilen form, türe göre değişen varsayılanlarını burada yazar.
end;

function TfrmEntityEdit.ValidateData(out AMessage: string): Boolean;
var
  LDecimal: Double;
  LIndex: Integer;
  LInvalid: TWinControl;
  LNameEN: TComponent;
begin
  AMessage := '';
  LInvalid := nil;
  LNameEN  := FindComponent(C_CONTROL_NAME_EN);
  if (LNameEN is TCustomEdit) and (Trim(TCustomEdit(LNameEN).Text) = '') then
  begin
    LInvalid := TWinControl(LNameEN);
    AMessage := TLocalizer.Text('EntityEdit.NameRequired', 'The English name is required.');
  end;
  // Ondalıklı sayı alanları: ilk geçersiz alan bildirilir.
  for LIndex := 0 to ComponentCount - 1 do
  begin
    if (LInvalid = nil) and IsDecimalField(Components[LIndex]) and
      not TryParseDecimal(TCustomEdit(Components[LIndex]).Text, LDecimal) then
    begin
      LInvalid := TWinControl(Components[LIndex]);
      AMessage := Format(TLocalizer.Text('EntityEdit.InvalidNumber', '"%s" is not a valid number.'),
        [TCustomEdit(Components[LIndex]).Text]);
    end;
  end;
  Result := LInvalid = nil;
  if not Result and LInvalid.CanFocus then
    LInvalid.SetFocus;
end;

procedure TfrmEntityEdit.CollectData;
var
  LJson: TJSONValue;
  LVersion: Int64;
begin
  FSaveJson := ControlsToJson;
  // Dil detayları formunda değişiklik yapıldıysa bütün dillerin metinleri de gönderilir
  // (yordamdaki @NamesJson / @HintsJson); yapılmadıysa gönderilmez ve diğer dillere dokunulmaz.
  // Kaydın okunduğu sürüm (varsa) her zaman gönderilir (yordamdaki @RowVersion).
  if LanguageTextsEdited or ((Mode = emEdit) and (FRowVersion <> '')) then
  begin
    LJson := TJSONObject.ParseJSONValue(FSaveJson);
    try
      if LJson is TJSONObject then
      begin
        if LanguageTextsEdited then
        begin
          TJSONObject(LJson).AddPair(C_FIELD_NAMES_JSON, LanguageNamesJson);
          TJSONObject(LJson).AddPair(C_FIELD_HINTS_JSON, LanguageHintsJson);
        end;
        if (Mode = emEdit) and TryStrToInt64(FRowVersion, LVersion) then
          TJSONObject(LJson).AddPair(C_FIELD_ROW_VERSION, TJSONNumber.Create(LVersion));
        FSaveJson := LJson.ToJSON;
      end;
    finally
      LJson.Free;
    end;
  end;
end;

// Arka plan thread'inde çalışır. Yeni kayıtta numara 0 gönderilir; sunucu ekler ve numarayı döndürür.
procedure TfrmEntityEdit.SaveData;
begin
  if Mode = emNew then
    FSavedID := TAppContext.Client.EntitySave(EntityName, 0, FSaveJson)
  else
    FSavedID := TAppContext.Client.EntitySave(EntityName, FRecordID, FSaveJson);
  // Bu tablodan okunan seçme listeleri eskidi; ilk kullanımda yeniden okunur.
  TEntityLookups.Invalidate(EntityName);
end;

procedure TfrmEntityEdit.AfterSave;
begin
  FRecordID := FSavedID;
end;

// Arka plan thread'inde çalışır.
procedure TfrmEntityEdit.DeleteData;
begin
  TAppContext.Client.EntityDelete(EntityName, FRecordID);
  TEntityLookups.Invalidate(EntityName);
end;

end.
