unit uCaptionRepository;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  FireDAC.Comp.Client;

const
  C_CAPTION_TYPE_LABEL   = 1003;  // caption, label ve benzeri arayüz metinleri
  C_CAPTION_TYPE_MESSAGE = 1005;  // sistem mesajları

type
  TCaptionUpdate = record
    CaptionID: Integer;
    CaptionType: Integer;
    Language: string;
    NameEN: string;
    NameTR: string;
    NameUser: string;
    HintEN: string;
    HintTR: string;
    HintUser: string;
    IconID: Integer;
    Level: Integer;
    Group: Integer;
    Lines: Integer;
    Order: Integer;
    TruvaID: Integer;
    ReferenceID: Integer;
    LabelSets: string;
    /// Dil detayları; bkz. TCaptionUpdateRequest.NamesJson.
    NamesJson: string;
    HintsJson: string;
    GroupCode: string;
    Category: Integer;
    Status: Integer;
    IsGroup: Boolean;
    IsDefault: Boolean;
    IsSpecial: Boolean;
    /// Yalnızca okumada dolar.
    CaptionCode: string;
    UserID: Integer;
    UserTerminal: string;
  end;

  ECaptionSaveFailed = class(Exception);

  /// [system].[Captions] okuma ve yazma işlemleri. Burada SQL metni yoktur; tüm sorgular
  /// Sql\003_caption_procedures.sql dosyasındaki saklı yordamlardadır. Dil metinlerinin
  /// CaptionName / CaptionHint JSON'una işlenmesi de sunucuda yapılır.
  /// Yazma yetkisi de yordamda denetlenir ([system].[RequireGrant], Captions formu FormID 11300).
  /// İş hataları (yetki yok, kayıt yok, metin çok uzun, eşzamanlı değişiklik) yordamdan veritabanı hatası
  /// olarak gelir ve TApiErrorMapper tarafından HTTP yanıtına çevrilir; burada yakalanmaz.
  /// Bağlantının sahibi çağırandır.
  TCaptionRepository = class
  strict private
    FConnection: TFDConnection;
    /// [system].[SaveCaption] çağırır ve işlenen kaydın CaptionID değerini döndürür.
    function Save(const ARequest: string; const AUpdate: TCaptionUpdate): Integer;
  public
    constructor Create(AConnection: TFDConnection);
    /// Aktif kayıt sayısı ve son değişiklik zamanından üretilen sürüm; kayıt eklenince,
    /// silinince ya da değişince farklılaşır.
    function CurrentVersion: string;
    /// AJson'a "items" dizisini ekler. Her satır sabit sıralı bir dizidir:
    ///   [CaptionID, CaptionType, IconID, Level, NameEN, NameUser, HintEN, HintUser]
    /// İngilizce metin her zaman gönderilir. Kullanıcı dilindeki metin İngilizcesiyle aynıysa
    /// ya da yoksa boş gönderilir; istemci bu durumda İngilizcesini kullanır.
    procedure FillCaptions(const ALanguage: string; AJson: TJSONObject);
    /// Kaydın tüm alanlarını okur (giriş formu için). Kayıt yoksa ya da silinmişse False döner.
    function GetCaption(ACaptionID: Integer; const ALanguage: string; out ACaption: TCaptionUpdate): Boolean;
    /// İngilizce ve Türkçe metinler her zaman yazılır; AUpdate.Language bunların dışında bir dilse
    /// o dildeki metin de yazılır. Diğer dillerdeki metinlere dokunulmaz.
    procedure UpdateCaption(const AUpdate: TCaptionUpdate);
    /// Yeni kayıt ekler ve CaptionID değerini döndürür. Numara ve CaptionCode sunucuda üretilir.
    function CreateCaption(const AUpdate: TCaptionUpdate): Integer;
    /// Kaydı silinmiş işaretler (Active = 9); satır silinmez.
    procedure DeleteCaption(const AUpdate: TCaptionUpdate);
  end;

implementation

uses
  System.Variants,
  Data.DB,
  FireDAC.Stan.Param,
  uApiStoredProc;

const
  C_SCHEMA       = 'system';
  C_PROC_VERSION = 'GetCaptionVersion';
  C_PROC_LIST    = 'GetCaptionList';
  C_PROC_ITEM    = 'GetCaptionItem';
  C_PROC_SAVE    = 'SaveCaption';

  // Yanıtın yapısı değişince artırılır; böylece istemcideki eski biçimli kopya
  // hiçbir zaman "güncel" sayılmaz.
  C_VERSION_FORMAT = 'f2-';

  C_REQUEST_CREATE = 'CREATE';
  C_REQUEST_UPDATE = 'UPDATE';
  C_REQUEST_DELETE = 'DELETE';

  // [system].[SaveCaption] sonucundaki RequestResult değeri
  C_RESULT_OK = 1;

  C_MAX_GROUP_CODE    = 20;
  C_MAX_USER_TERMINAL = 60;

constructor TCaptionRepository.Create(AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TCaptionRepository.CurrentVersion: string;
var
  LProc: TFDStoredProc;
begin
  LProc := TApiStoredProc.New(FConnection, C_SCHEMA, C_PROC_VERSION);
  try
    LProc.Open;
    Result := C_VERSION_FORMAT + LProc.FieldByName('CaptionVersion').AsString;
  finally
    LProc.Free;
  end;
end;

// İngilizcesiyle aynı olan metin boş gönderilir; yanıt küçülür, istemci İngilizcesine düşer.
function UserTextOrEmpty(const AUserText: string; const AEnglishText: string): string;
begin
  if AUserText = AEnglishText then
    Result := ''
  else
    Result := AUserText;
end;

procedure TCaptionRepository.FillCaptions(const ALanguage: string; AJson: TJSONObject);
var
  LItems: TJSONArray;
  LProc: TFDStoredProc;
  LRow: TJSONArray;
begin
  LItems := TJSONArray.Create;
  AJson.AddPair('items', LItems);
  LProc := TApiStoredProc.New(FConnection, C_SCHEMA, C_PROC_LIST);
  try
    TApiStoredProc.Param(LProc, 'Language').Value := ALanguage;
    LProc.Open;
    while not LProc.Eof do
    begin
      LRow := TJSONArray.Create;
      LItems.AddElement(LRow);
      LRow.Add(LProc.FieldByName('CaptionID').AsInteger);
      LRow.Add(LProc.FieldByName('CaptionType').AsInteger);
      LRow.Add(LProc.FieldByName('IconID').AsInteger);
      LRow.Add(LProc.FieldByName('Level').AsInteger);
      LRow.Add(LProc.FieldByName('NameEN').AsString);
      LRow.Add(UserTextOrEmpty(LProc.FieldByName('NameUser').AsString, LProc.FieldByName('NameEN').AsString));
      LRow.Add(LProc.FieldByName('HintEN').AsString);
      LRow.Add(UserTextOrEmpty(LProc.FieldByName('HintUser').AsString, LProc.FieldByName('HintEN').AsString));
      LProc.Next;
    end;
  finally
    LProc.Free;
  end;
end;

function TCaptionRepository.GetCaption(ACaptionID: Integer; const ALanguage: string;
  out ACaption: TCaptionUpdate): Boolean;
var
  LProc: TFDStoredProc;
begin
  ACaption := Default(TCaptionUpdate);
  LProc    := TApiStoredProc.New(FConnection, C_SCHEMA, C_PROC_ITEM);
  try
    TApiStoredProc.Param(LProc, 'CaptionID').Value := ACaptionID;
    TApiStoredProc.Param(LProc, 'Language').Value  := ALanguage;
    LProc.Open;
    Result := not LProc.Eof;
    if Result then
    begin
      ACaption.CaptionID   := LProc.FieldByName('CaptionID').AsInteger;
      ACaption.CaptionType := LProc.FieldByName('CaptionType').AsInteger;
      ACaption.CaptionCode := LProc.FieldByName('CaptionCode').AsString;
      ACaption.Language    := ALanguage;
      ACaption.NameEN      := LProc.FieldByName('NameEN').AsString;
      ACaption.NameTR      := LProc.FieldByName('NameTR').AsString;
      ACaption.NameUser    := LProc.FieldByName('NameUser').AsString;
      ACaption.HintEN      := LProc.FieldByName('HintEN').AsString;
      ACaption.HintTR      := LProc.FieldByName('HintTR').AsString;
      ACaption.HintUser    := LProc.FieldByName('HintUser').AsString;
      ACaption.IconID      := LProc.FieldByName('IconID').AsInteger;
      ACaption.Level       := LProc.FieldByName('Level').AsInteger;
      ACaption.Group       := LProc.FieldByName('Group').AsInteger;
      ACaption.Lines       := LProc.FieldByName('Lines').AsInteger;
      ACaption.Order       := LProc.FieldByName('Order').AsInteger;
      ACaption.TruvaID     := LProc.FieldByName('TruvaID').AsInteger;
      ACaption.ReferenceID := LProc.FieldByName('ReferenceID').AsInteger;
      ACaption.LabelSets   := LProc.FieldByName('LabelSets').AsString;
      ACaption.NamesJson   := LProc.FieldByName('NamesJson').AsString;
      ACaption.HintsJson   := LProc.FieldByName('HintsJson').AsString;
      ACaption.GroupCode   := LProc.FieldByName('GroupCode').AsString;
      ACaption.Category    := LProc.FieldByName('Category').AsInteger;
      ACaption.Status      := LProc.FieldByName('Status').AsInteger;
      ACaption.IsGroup     := LProc.FieldByName('IsGroup').AsBoolean;
      ACaption.IsDefault   := LProc.FieldByName('IsDefault').AsBoolean;
      ACaption.IsSpecial   := LProc.FieldByName('IsSpecial').AsBoolean;
    end;
  finally
    LProc.Free;
  end;
end;

function TCaptionRepository.Save(const ARequest: string; const AUpdate: TCaptionUpdate): Integer;
var
  LProc: TFDStoredProc;
  LResult: Integer;

  procedure SetParam(const AName: string; const AValue: Variant);
  begin
    TApiStoredProc.Param(LProc, AName).Value := AValue;
  end;

begin
  LProc := TApiStoredProc.New(FConnection, C_SCHEMA, C_PROC_SAVE);
  try
    SetParam('Request', ARequest);
    SetParam('CaptionID', AUpdate.CaptionID);
    SetParam('CaptionType', AUpdate.CaptionType);
    SetParam('Language', AUpdate.Language);
    SetParam('NameEN', AUpdate.NameEN);
    SetParam('NameTR', AUpdate.NameTR);
    SetParam('NameUser', AUpdate.NameUser);
    SetParam('HintEN', AUpdate.HintEN);
    SetParam('HintTR', AUpdate.HintTR);
    SetParam('HintUser', AUpdate.HintUser);
    SetParam('Group', AUpdate.Group);
    SetParam('Lines', AUpdate.Lines);
    SetParam('Order', AUpdate.Order);
    SetParam('TruvaID', AUpdate.TruvaID);
    SetParam('ReferenceID', AUpdate.ReferenceID);
    SetParam('LabelSets', AUpdate.LabelSets);
    // Boş metin NULL gider: yordam diğer dillere dokunmaz.
    if AUpdate.NamesJson = '' then
      TApiStoredProc.Param(LProc, 'NamesJson').Clear
    else
      SetParam('NamesJson', AUpdate.NamesJson);
    if AUpdate.HintsJson = '' then
      TApiStoredProc.Param(LProc, 'HintsJson').Clear
    else
      SetParam('HintsJson', AUpdate.HintsJson);
    SetParam('GroupCode', Copy(AUpdate.GroupCode, 1, C_MAX_GROUP_CODE));
    SetParam('Category', AUpdate.Category);
    SetParam('Level', AUpdate.Level);
    SetParam('Status', AUpdate.Status);
    SetParam('IsGroup', Ord(AUpdate.IsGroup));
    SetParam('IsDefault', Ord(AUpdate.IsDefault));
    SetParam('IsSpecial', Ord(AUpdate.IsSpecial));
    SetParam('IconID', AUpdate.IconID);
    SetParam('UserId', AUpdate.UserID);
    SetParam('UserTerminal', Copy(AUpdate.UserTerminal, 1, C_MAX_USER_TERMINAL));
    LProc.Open;
    if LProc.Eof then
      raise ECaptionSaveFailed.Create('SaveCaption returned no result');
    LResult := LProc.FieldByName('RequestResult').AsInteger;
    Result  := LProc.FieldByName('ItemID').AsInteger;
  finally
    LProc.Free;
  end;
  if LResult <> C_RESULT_OK then
    raise ECaptionSaveFailed.CreateFmt('SaveCaption failed (result %d)', [LResult]);
end;

procedure TCaptionRepository.UpdateCaption(const AUpdate: TCaptionUpdate);
begin
  Save(C_REQUEST_UPDATE, AUpdate);
end;

function TCaptionRepository.CreateCaption(const AUpdate: TCaptionUpdate): Integer;
begin
  Result := Save(C_REQUEST_CREATE, AUpdate);
end;

procedure TCaptionRepository.DeleteCaption(const AUpdate: TCaptionUpdate);
begin
  Save(C_REQUEST_DELETE, AUpdate);
end;

end.
