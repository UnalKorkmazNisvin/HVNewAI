unit uMobileApiJson;

// Mobil istemcinin platformdan bağımsız JSON işleri: oturum yanıtı, hata gövdesi, liste satırları ve arama.
// Ağ ya da FMX kullanmaz; HVTests (TestMobileApiJson) Win64'te doğrudan dener.

interface

type
  /// AuthService.TLoginResponse alanları (auth/login, auth/refresh).
  TMobileSession = record
    AccessToken: string;
    RefreshToken: string;
    ExpiresIn: Integer;
    UsersID: Integer;
    LoginName: string;
    FullName: string;
    LanguageCode: string;
    MustChangePassword: Boolean;
    function IsAuthenticated: Boolean;
  end;

  /// [operation].[GetOperationsList] satırı (Sql\051). Name: kullanıcı dilindeki ad, yoksa İngilizce.
  TOperationRow = record
    OperationID: Integer;
    /// [operation].[OperationTypes](): 1611 / 1612 uçak marka / model, 1631-1634 araç marka / model / tip / yakıt.
    Types: Integer;
    Code: string;
    Name: string;
    ReferenceName: string;
    UsageText: string;
    Status: Integer;
  end;

  TMobileApiJson = class
  public
    /// Oturum yanıtını okur. Bazı XData sürümleri sonucu {"value":{...}} içinde döndürür; ikisi de okunur.
    /// JSON nesnesi değilse ya da token yoksa False.
    class function TryParseSession(const AContent: string; out ASession: TMobileSession): Boolean; static;
    /// {"error":{"code":"..","message":".."}} gövdesinden mesajı alır; yoksa ADefault.
    class function ErrorMessage(const AContent: string; const ADefault: string): string; static;
    class function LoginBody(const AUserName: string; const APassword: string; AClientType: Integer;
      const ADeviceName: string): string; static;
    class function RefreshBody(const ARefreshToken: string): string; static;
    /// {"items":[...],"total":n} yanıtını operasyon satırlarına çevirir. Biçim bozuksa boş dizi.
    class function ParseOperations(const AContent: string): TArray<TOperationRow>; static;
    /// Tür numarasının İngilizce adı (Sql\051); bilinmeyen numara olduğu gibi.
    class function OperationTypeName(ATypes: Integer): string; static;
    /// Status: 1 aktif, 0 pasif (Sql\082 toplu durum).
    class function StatusText(AStatus: Integer): string; static;
    /// Türkçe küçük harf: "I" -> "ı", "İ" -> "i"; diğerleri değişmez kültürle küçültülür.
    class function TurkishLower(const AValue: string): string; static;
    /// Aranan metin kod, ad, üst kayıt ya da kullanımda geçiyorsa True. Boş arama her satıra uyar.
    class function Matches(const ARow: TOperationRow; const ASearch: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  uJsonHelper;

const
  C_STATUS_ACTIVE = 1;

{ TMobileSession }

function TMobileSession.IsAuthenticated: Boolean;
begin
  Result := (AccessToken <> '') and (RefreshToken <> '');
end;

{ TMobileApiJson }

class function TMobileApiJson.TryParseSession(const AContent: string; out ASession: TMobileSession): Boolean;
var
  LJson: TJSONValue;
  LRoot: TJSONObject;
begin
  ASession := Default(TMobileSession);
  LJson    := TJSONObject.ParseJSONValue(AContent);
  try
    if LJson is TJSONObject then
    begin
      LRoot := TJSONObject(LJson);
      if TJsonHelper.Find(LRoot, 'value') is TJSONObject then
        LRoot := TJSONObject(TJsonHelper.Find(LRoot, 'value'));
      ASession.AccessToken        := TJsonHelper.Str(LRoot, 'AccessToken');
      ASession.RefreshToken       := TJsonHelper.Str(LRoot, 'RefreshToken');
      ASession.ExpiresIn          := TJsonHelper.Int(LRoot, 'ExpiresIn');
      ASession.UsersID            := TJsonHelper.Int(LRoot, 'UsersID');
      ASession.LoginName          := TJsonHelper.Str(LRoot, 'LoginName');
      ASession.FullName           := TJsonHelper.Str(LRoot, 'FullName');
      ASession.LanguageCode       := TJsonHelper.Str(LRoot, 'LanguageCode');
      ASession.MustChangePassword := TJsonHelper.Bool(LRoot, 'MustChangePassword');
    end;
  finally
    LJson.Free;
  end;
  Result := ASession.IsAuthenticated;
end;

class function TMobileApiJson.ErrorMessage(const AContent: string; const ADefault: string): string;
var
  LError: TJSONValue;
  LJson: TJSONValue;
begin
  Result := '';
  LJson  := TJSONObject.ParseJSONValue(AContent);
  try
    if LJson is TJSONObject then
    begin
      LError := TJsonHelper.Find(TJSONObject(LJson), 'error');
      if LError is TJSONObject then
        Result := TJsonHelper.Str(TJSONObject(LError), 'message');
    end;
  finally
    LJson.Free;
  end;
  if Result = '' then
    Result := ADefault;
end;

class function TMobileApiJson.LoginBody(const AUserName: string; const APassword: string; AClientType: Integer;
  const ADeviceName: string): string;
var
  LBody: TJSONObject;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('UserName', AUserName);
    LBody.AddPair('Password', APassword);
    LBody.AddPair('ClientType', TJSONNumber.Create(AClientType));
    LBody.AddPair('DeviceName', ADeviceName);
    Result := LBody.ToJSON;
  finally
    LBody.Free;
  end;
end;

class function TMobileApiJson.RefreshBody(const ARefreshToken: string): string;
var
  LBody: TJSONObject;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('RefreshToken', ARefreshToken);
    Result := LBody.ToJSON;
  finally
    LBody.Free;
  end;
end;

class function TMobileApiJson.ParseOperations(const AContent: string): TArray<TOperationRow>;
var
  LCount: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LName: string;
begin
  Result := nil;
  LJson  := TJSONObject.ParseJSONValue(AContent);
  try
    if LJson is TJSONObject then
    begin
      LItems := TJsonHelper.Find(TJSONObject(LJson), 'items');
      if LItems is TJSONArray then
      begin
        SetLength(Result, TJSONArray(LItems).Count);
        LCount := 0;
        for LIndex := 0 to TJSONArray(LItems).Count - 1 do
        begin
          if TJSONArray(LItems).Items[LIndex] is TJSONObject then
          begin
            LItem := TJSONObject(TJSONArray(LItems).Items[LIndex]);
            LName := TJsonHelper.Str(LItem, 'NameUser');
            if LName = '' then
              LName := TJsonHelper.Str(LItem, 'NameEN');
            Result[LCount].OperationID   := TJsonHelper.Int(LItem, 'OperationID');
            Result[LCount].Types         := TJsonHelper.Int(LItem, 'Types');
            Result[LCount].Code          := TJsonHelper.Str(LItem, 'Code');
            Result[LCount].Name          := LName;
            Result[LCount].ReferenceName := TJsonHelper.Str(LItem, 'ReferenceName');
            Result[LCount].UsageText     := TJsonHelper.Str(LItem, 'UsageText');
            Result[LCount].Status        := TJsonHelper.Int(LItem, 'Status');
            Inc(LCount);
          end;
        end;
        SetLength(Result, LCount);
      end;
    end;
  finally
    LJson.Free;
  end;
end;

class function TMobileApiJson.OperationTypeName(ATypes: Integer): string;
begin
  case ATypes of
    1611:
      Result := 'Aircraft Brands';
    1612:
      Result := 'Aircraft Models';
    1631:
      Result := 'Vehicle Brands';
    1632:
      Result := 'Vehicle Models';
    1633:
      Result := 'Vehicle Types';
    1634:
      Result := 'Vehicle Fuel Types';
  else
    Result := IntToStr(ATypes);
  end;
end;

class function TMobileApiJson.StatusText(AStatus: Integer): string;
begin
  if AStatus = C_STATUS_ACTIVE then
    Result := 'Active'
  else
    Result := 'Passive';
end;

class function TMobileApiJson.TurkishLower(const AValue: string): string;
begin
  Result := AValue.Replace('İ', 'i').Replace('I', 'ı').ToLowerInvariant;
end;

class function TMobileApiJson.Matches(const ARow: TOperationRow; const ASearch: string): Boolean;
var
  LTerm: string;
begin
  LTerm := TurkishLower(ASearch.Trim);
  Result := (LTerm = '')
    or TurkishLower(ARow.Code).Contains(LTerm)
    or TurkishLower(ARow.Name).Contains(LTerm)
    or TurkishLower(ARow.ReferenceName).Contains(LTerm)
    or TurkishLower(ARow.UsageText).Contains(LTerm)
    or TurkishLower(OperationTypeName(ARow.Types)).Contains(LTerm);
end;

end.
