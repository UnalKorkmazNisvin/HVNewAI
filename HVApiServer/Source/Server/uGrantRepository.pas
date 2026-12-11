unit uGrantRepository;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  FireDAC.Comp.Client;

const
  // [system].[UsersGrants].[Grants] değerleri (CaptionID). Seviyeler kümülatiftir: küçük numara
  // daha yetkilidir ve kendisinden büyük numaraların işlemlerini de yapar.
  C_GRANT_ADMIN      = 10439;
  C_GRANT_SUPERVISOR = 10440;
  C_GRANT_DELETE     = 10441;
  C_GRANT_UPDATE     = 10442;
  C_GRANT_CREATE     = 10443;
  C_GRANT_READ       = 10444;

type
  /// Kullanıcı yetkileri ([system].[UsersGrants]). Burada SQL metni yoktur; sorgular
  /// Sql\006_user_grants.sql dosyasındaki yordamlardadır. Bağlantının sahibi çağırandır.
  TGrantRepository = class
  strict private
    FConnection: TFDConnection;
  public
    constructor Create(AConnection: TFDConnection);
    /// AJson'a "items" dizisini ekler. Her satır sabit sıralı bir dizidir:
    ///   [Form, SysType, Product, Module, Grants, Delete, Reports]
    /// Kullanıcı satırı profil satırını ezmiş, pasif satırlar elenmiş olarak gelir.
    procedure FillGrants(AUsersID: Integer; AJson: TJSONObject);
    /// AJson'a form ve rapor listesini "items" dizisi olarak ekler ([system].[System], Type 1013 ve 1014):
    ///   [SystemID, Type, IconID, Level, NameEN, NameUser, HintEN, HintUser]
    /// İngilizce metin her zaman gönderilir; kullanıcı dilindeki metin İngilizcesiyle aynıysa boştur.
    procedure FillForms(const ALanguage: string; AJson: TJSONObject);
    /// Kullanıcının AFormID formunda en az ALevel (C_GRANT_...) yetkisi yoksa veritabanı 50403
    /// fırlatır; TApiErrorMapper bunu HTTP 403 yanıtına çevirir. Servis metotları yazma işleminden
    /// önce çağırır: istemcideki düğme kontrolü tek başına güvenlik sağlamaz.
    procedure RequireGrant(AUsersID: Integer; AFormID: Integer; ALevel: Integer);
  end;

implementation

uses
  Data.DB,
  FireDAC.Stan.Param,
  uApiStoredProc;

const
  C_SCHEMA       = 'system';
  C_PROC_FORMS   = 'GetFormList';
  C_PROC_GRANTS  = 'GetUserGrants';
  C_PROC_REQUIRE = 'RequireGrant';

constructor TGrantRepository.Create(AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

procedure TGrantRepository.FillGrants(AUsersID: Integer; AJson: TJSONObject);
var
  LItems: TJSONArray;
  LProc: TFDStoredProc;
  LRow: TJSONArray;
begin
  LItems := TJSONArray.Create;
  AJson.AddPair('items', LItems);
  LProc := TApiStoredProc.New(FConnection, C_SCHEMA, C_PROC_GRANTS);
  try
    TApiStoredProc.Param(LProc, 'UsersID').Value := AUsersID;
    LProc.Open;
    while not LProc.Eof do
    begin
      LRow := TJSONArray.Create;
      LItems.AddElement(LRow);
      LRow.Add(LProc.FieldByName('Form').AsInteger);
      LRow.Add(LProc.FieldByName('SysType').AsInteger);
      LRow.Add(LProc.FieldByName('Product').AsInteger);
      LRow.Add(LProc.FieldByName('Module').AsInteger);
      LRow.Add(LProc.FieldByName('Grants').AsInteger);
      LRow.Add(LProc.FieldByName('Delete').AsInteger);
      LRow.Add(LProc.FieldByName('Reports').AsInteger);
      LProc.Next;
    end;
  finally
    LProc.Free;
  end;
end;

function UserTextOrEmpty(const AUserText: string; const AEnglishText: string): string;
begin
  if AUserText = AEnglishText then
    Result := ''
  else
    Result := AUserText;
end;

procedure TGrantRepository.FillForms(const ALanguage: string; AJson: TJSONObject);
var
  LItems: TJSONArray;
  LProc: TFDStoredProc;
  LRow: TJSONArray;
begin
  LItems := TJSONArray.Create;
  AJson.AddPair('items', LItems);
  LProc := TApiStoredProc.New(FConnection, C_SCHEMA, C_PROC_FORMS);
  try
    TApiStoredProc.Param(LProc, 'Language').Value := ALanguage;
    LProc.Open;
    while not LProc.Eof do
    begin
      LRow := TJSONArray.Create;
      LItems.AddElement(LRow);
      LRow.Add(LProc.FieldByName('SystemID').AsInteger);
      LRow.Add(LProc.FieldByName('Type').AsInteger);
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

procedure TGrantRepository.RequireGrant(AUsersID: Integer; AFormID: Integer; ALevel: Integer);
var
  LProc: TFDStoredProc;
begin
  LProc := TApiStoredProc.New(FConnection, C_SCHEMA, C_PROC_REQUIRE);
  try
    TApiStoredProc.Param(LProc, 'UsersID').Value := AUsersID;
    TApiStoredProc.Param(LProc, 'Form').Value    := AFormID;
    TApiStoredProc.Param(LProc, 'Level').Value   := ALevel;
    LProc.ExecProc;
  finally
    LProc.Free;
  end;
end;

end.
