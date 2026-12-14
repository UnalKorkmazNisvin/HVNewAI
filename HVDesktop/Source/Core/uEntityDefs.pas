unit uEntityDefs;

interface

type
  /// Liste ekranındaki bir sütun. FieldName sunucudan gelen kolon adıdır. İki ad sütunu vardır:
  /// C_COLUMN_NAME İngilizce adı, C_COLUMN_NAME_USER ikinci dildeki adı gösterir (kullanıcının dili;
  /// kullanıcı İngilizce kullanıyorsa Türkçe). İkinci sütunun başlığı dil koduyla yazılır: "Name (TR)".
  /// Başlık: CaptionID > 0 ise o caption kaydının metni (kullanıcının dilinde), yoksa Title (İngilizce).
  /// Ekranda gösterilecek başlık her zaman TEntityDefs.ColumnTitle ile alınır.
  TEntityColumn = record
    FieldName: string;
    Title: string;
    Width: Integer;
    CaptionID: Integer;
  end;

  /// Liste ekranının solundaki seçim listesi: listede seçilen kayıt, asıl listeyi süzer.
  /// Örnek: System > Forms ekranında solda modüller durur; seçilen modülün formları listelenir.
  /// Entity boşsa yan liste yoktur.
  TEntitySideFilter = record
    /// Yan listenin okunduğu tablo (entities uçlarındaki ad) ve başlığı.
    Entity: string;
    Title: string;
    /// Yan listenin tür süzgeci (ör. 'Type' = 1012 modüller) ve kayıt numarası kolonu.
    TypeField: string;
    TypeValue: Integer;
    KeyField: string;
    /// Asıl listenin yordamındaki süzgeç parametresi (ör. 'Module'); seçilen kaydın numarası gönderilir.
    FilterField: string;
    /// True: satırlar [Order] değerine göre girintilenmez / kalın yazılmaz (ör. oteller: Order bir sıra
    /// numarasıdır, kırılım değildir).
    Flat: Boolean;
  end;

  /// Liste ekranındaki seçim kutusu (arama kutusunun solunda): listeyi bir alana göre süzer; ilk seçenek "All".
  /// Alt menüye ayrılmayan ama türlere göre süzülmek istenen tablolar içindir (ör. Operators: operatör tipi,
  /// Hotels: otel / otel grubu).
  TEntityListFilter = record
    /// Liste yordamının süzgeç parametresi (ör. 'CategoryID'); boşsa seçim kutusu yoktur.
    Field: string;
    /// Etiketin caption kaydı ve kayıt bulunamazsa gösterilecek metin.
    CaptionID: Integer;
    Title: string;
    /// Seçenekler bir seçim listesinden (TLabelSets) gelir; gönderilen değer öğenin CaptionID'sidir.
    LabelSet: string;
    /// LabelSet boşsa sabit seçenekler: gönderilecek değerler, adlarının caption kayıtları ve yedek metinleri
    /// (üç dizi aynı uzunluktadır).
    Values: TArray<Integer>;
    Captions: TArray<Integer>;
    Texts: TArray<string>;
    /// LabelSet boş, Entity doluysa seçenekler bir tablonun kayıtlarıdır (ör. 'system' + 1011: ürünler);
    /// gönderilen değer kaydın numarasıdır. Liste açılırken sunucudan okunur; pasif kayıtlar alınmaz.
    Entity: string;
    EntityType: Integer;
    /// Açılışta seçili gelecek değer (0 ya da seçeneklerde yoksa "All").
    DefaultValue: Integer;
    /// True: seçim, yan listenin (Side) yordamına da aynı parametreyle gönderilir (yan liste de süzülür).
    ApplyToSide: Boolean;
  end;

  /// Genel liste ekranının (TfrmEntityList) bir tanım için bilmesi gerekenler.
  /// Ana tablolar türle alt tanımlara ayrılır (ör. Commons: 1151 Board Types, 1152 Room Types).
  /// Tablonun sütunları ve alan adları TEntityDefs.TryTableDef ile gelir; alt tanımın türü, form
  /// numarası ve başlığı sunucudaki [system].[EntityForms] listesinden doldurulur.
  TEntityDef = record
    /// Sunucudaki ad (entities uçları): 'system', 'commons', ...
    Name: string;
    /// Form listesinde başlık bulunamazsa gösterilecek İngilizce başlık.
    Title: string;
    /// [system].[System].[SystemID]: başlık ve yetki bu numaradan gelir.
    FormID: Integer;
    /// Kayıt numarasının kolon adı.
    KeyField: string;
    /// Tür alanının adı: liste yordamının süzgeç parametresi ve giriş formundaki alan ('Type',
    /// 'CommonType', ...). Boşsa tablonun türü yoktur.
    TypeFilter: string;
    /// Alt tanımın türü. 0 ise liste tüm türleri gösterir ve tür kutusuyla süzülür; > 0 ise liste
    /// yalnızca bu türü gösterir, yeni kayıt bu türle açılır ve tür alanı değiştirilemez.
    TypeValue: Integer;
    /// False: tablonun çok dilli adı yoktur, listeye dil gönderilmez.
    HasLanguage: Boolean;
    /// True: tablo türle alt tanımlara ayrılır ve menüde alt tanımlarıyla görünür.
    /// False: tablo menüde tek öğedir (ör. Users).
    HasSubTypes: Boolean;
    /// True: liste ve bu tablodan açılan arama listeleri ada göre sıralanmaz; sunucunun sırasıyla gösterilir
    /// (ör. System: Type, Group, Lines, Order). Varsayılan False: ada göre.
    ServerOrder: Boolean;
    Columns: TArray<TEntityColumn>;
    /// Varsa liste ekranının solundaki seçim listesi (bkz. TEntityDefs.ApplyTypeRules).
    Side: TEntitySideFilter;
    /// Varsa liste ekranındaki seçim kutusu.
    ListFilter: TEntityListFilter;
  end;

  /// Tanım tablolarının liste ekranı ayarları. Tanımlar sunucudadır ([system].[ScreenDefs] / [ScreenColumns] /
  /// [ScreenFilterOptions], Ö3) ve oturum açılınca TScreenDefs.Load ile okunur; yeni tablo ya da sütun yeni
  /// numaralı bir SQL script'iyle eklenir, bu unit'e kod yazılmaz.
  TEntityDefs = class
  public
    /// Sütunun ekranda gösterilecek başlığı: caption kaydındaki metin (yoksa Title). Ad sütunlarında dil
    /// kodu eklenir: "Name (EN)" ve ikinci dil için "Name (TR)" (TLocalizer.ListLanguage).
    class function ColumnTitle(const AColumn: TEntityColumn): string; static;
    /// Ad sütununun başlığı: "<Name> (<ALanguage>)"; "Name" caption kaydından gelir.
    class function NameTitle(const ALanguage: string): string; static;
    /// Sunucudaki tablo adına göre (büyük/küçük harfe bakılmaz) tablonun temel tanımını verir
    /// ([system].[ScreenDefs], TypeValue = 0). Tanımı olmayan tablolar için False döner.
    class function TryTableDef(const AEntity: string; out ADef: TEntityDef): Boolean; static;
    /// Alt tanıma (ADef.TypeValue) özgü ekran tanımını uygular; TypeValue verildikten sonra çağrılır. Sunucuda
    /// (Name, TypeValue) satırı varsa tanımın yerine geçer (FormID ve Title korunur); yoksa tanım değişmez.
    /// Örnek: System > Forms (1013) ve Reports (1014): solda modüller, seçilen modülün kayıtları listelenir.
    class procedure ApplyTypeRules(var ADef: TEntityDef); static;
  end;

const
  C_COLUMN_NAME      = 'Name';      // İngilizce ad (ikon bu sütunda çizilir)
  C_COLUMN_NAME_USER = 'NameUser';  // ikinci dil sütunu: TLocalizer.ListLanguage dilindeki ad

implementation

uses
  System.SysUtils,
  uLocalizer,
  uScreenDefs;

const
  C_CAP_NAME          = 10587;   // Name / İsim
  C_TEXT_NAME         = 'Name';
  C_TITLE_NAME_FORMAT = '%s (%s)';
  C_LANGUAGE_EN       = 'EN';

class function TEntityDefs.NameTitle(const ALanguage: string): string;
begin
  Result := Format(C_TITLE_NAME_FORMAT, [TLocalizer.Caption(C_CAP_NAME, C_TEXT_NAME), ALanguage]);
end;

class function TEntityDefs.ColumnTitle(const AColumn: TEntityColumn): string;
begin
  if AColumn.FieldName = C_COLUMN_NAME then
    Result := NameTitle(C_LANGUAGE_EN)
  else if AColumn.FieldName = C_COLUMN_NAME_USER then
    Result := NameTitle(TLocalizer.ListLanguage)
  else if AColumn.CaptionID > 0 then
    Result := TLocalizer.Caption(AColumn.CaptionID, AColumn.Title)
  else
    Result := AColumn.Title;
end;

class function TEntityDefs.TryTableDef(const AEntity: string; out ADef: TEntityDef): Boolean;
begin
  Result := TScreenDefs.TryDef(AEntity, 0, ADef);
end;

class procedure TEntityDefs.ApplyTypeRules(var ADef: TEntityDef);
var
  LTyped: TEntityDef;
begin
  if (ADef.TypeValue <= 0) or not TScreenDefs.TryDef(ADef.Name, ADef.TypeValue, LTyped) then
    Exit;
  // Başlık ve form numarası menüdeki form kaydından gelir (TfrmMain); alt tanım satırı bunları değiştirmez.
  LTyped.FormID := ADef.FormID;
  LTyped.Title  := ADef.Title;
  ADef          := LTyped;
end;

end.
