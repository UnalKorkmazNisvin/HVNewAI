unit uApiRequestInfo;

interface

const
  /// İstemcinin her istekte gönderdiği başlık: çalıştığı makinenin adı.
  C_HEADER_CLIENT_TERMINAL = 'X-Client-Terminal';

type
  /// Geçerli isteğe ait, servislerin ortak kullandığı bilgiler.
  /// Yalnızca bir XData servis metodunun içinden çağrılır.
  TApiRequestInfo = class
  public
    /// Kayıtların CreatedTerminal / UpdatedTerminal alanına yazılan değer: istemci makinesinin adı.
    /// İstemci başlığı göndermemişse (eski sürüm, başka bir istemci) IP adresi kullanılır.
    /// Değer istemcinin beyanıdır; bilgi amaçlıdır, yetki kararında kullanılmaz.
    class function ClientTerminal: string; static;
    /// Token'daki kullanıcı numarası ("sub"). Oturum geçersizse HTTP 401 fırlatır.
    class function UsersID: Integer; static;
    /// İsteği yapanın IP adresi (en çok 45 karakter); vekil arkasındaysa vekilin bildirdiği adres (uApiClientAddress).
    class function ClientIp: string; static;
    /// İstek portalın dış adresinden mi geliyor (ayar "portalProxies")
    class function IsExternal: Boolean; static;
    /// Token'ın bitişi ("exp", Unix saniyesi, UTC). Claim yoksa 0.
    class function TokenExpiresAt: Int64; static;
  end;

implementation

uses
  System.SysUtils,
  Sparkle.Security,
  XData.Server.Module,
  XData.Sys.Exceptions,
  uApiClientAddress;

const
  C_MAX_IP       = 45;
  C_MAX_TERMINAL = 60;  // CreatedTerminal / UpdatedTerminal varchar(60)

// Başlık dışarıdan geldiği için yalnızca yazdırılabilir ASCII karakterler alınır.
function CleanTerminal(const AValue: string): string;
var
  LBuilder: TStringBuilder;
  LChar: Char;
begin
  LBuilder := TStringBuilder.Create;
  try
    for LChar in Trim(AValue) do
    begin
      if (LChar >= #32) and (LChar < #127) then
        LBuilder.Append(LChar);
    end;
    Result := Copy(LBuilder.ToString, 1, C_MAX_TERMINAL);
  finally
    LBuilder.Free;
  end;
end;

class function TApiRequestInfo.ClientTerminal: string;
var
  LContext: TXDataOperationContext;
begin
  Result   := '';
  LContext := TXDataOperationContext.Current;
  if LContext.Request.Headers.Exists(C_HEADER_CLIENT_TERMINAL) then
    Result := CleanTerminal(LContext.Request.Headers.Get(C_HEADER_CLIENT_TERMINAL));
  if Result = '' then
    Result := ClientIp;
end;

class function TApiRequestInfo.ClientIp: string;
var
  LContext: TXDataOperationContext;
begin
  LContext := TXDataOperationContext.Current;
  Result   := Copy(TApiClientAddress.ClientIp(LContext.Request.RemoteIp,
    LContext.Request.Headers.Get(C_HEADER_FORWARDED)), 1, C_MAX_IP);
end;

class function TApiRequestInfo.IsExternal: Boolean;
begin
  Result := TApiClientAddress.IsExternal(TXDataOperationContext.Current.Request.RemoteIp);
end;

class function TApiRequestInfo.UsersID: Integer;
var
  LClaim: TUserClaim;
  LUser: IUserIdentity;
begin
  Result := 0;
  LUser  := TXDataOperationContext.Current.Request.User;
  if LUser <> nil then
  begin
    LClaim := LUser.Claims.Find('sub');
    if LClaim <> nil then
      Result := StrToIntDef(LClaim.AsString, 0);
  end;
  if Result <= 0 then
    raise EXDataHttpUnauthorized.Create('The session is invalid; please sign in again');
end;

class function TApiRequestInfo.TokenExpiresAt: Int64;
var
  LClaim: TUserClaim;
  LUser: IUserIdentity;
begin
  Result := 0;
  LUser  := TXDataOperationContext.Current.Request.User;
  if LUser = nil then
    Exit;
  LClaim := LUser.Claims.Find('exp');
  if LClaim <> nil then
    Result := LClaim.AsInt64;
end;

end.
