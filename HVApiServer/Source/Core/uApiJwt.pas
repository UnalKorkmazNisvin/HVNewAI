unit uApiJwt;

interface

uses
  System.SysUtils;

const
  /// Kullanıcı grubu ([system].[UserGroupOf]): 1031 personel, 1032 otel, 1033 API kullanıcısı
  C_CLAIM_USER_GROUP = 'ugroup';
  /// Yalnızca parolasını değiştirmesi gereken kullanıcının token'ında bulunur (uApiPortalGuard)
  C_CLAIM_MUST_CHANGE = 'pwdchange';

type
  TApiJwtClaims = record
    UsersID: Integer;
    LoginName: string;
    FullName: string;
    UserType: Integer;
    LevelID: Integer;
    UserGroup: Integer;
    MustChange: Boolean;
    SessionId: string;
    LifetimeSeconds: Integer;
  end;

  /// HS256 imzalı access token üretir. REST isteklerinde doğrulamayı TJwtMiddleware yapar; WebSocket
  /// bağlantısında (XData dışında) TryReadToken kullanılır.
  /// Claim'ler: iss, sub (UsersID metin olarak), name, login, utype, level, ugroup, pwdchange, sid, iat, exp, jti
  TApiJwt = class
  public
    class function CreateToken(const AClaims: TApiJwtClaims; const ASecret: TBytes): string; static;
    /// Token'ı doğrular: biçim, algoritma (yalnızca HS256), imza, yayıncı (iss) ve süre (exp). Geçerliyse True
    /// döner; AUsersID "sub", AExpiresAt "exp" değeridir (Unix saniyesi, UTC). Geçersiz token'da exception
    /// fırlatmaz; token ve içeriği loglanmaz.
    class function TryReadToken(const AToken: string; const ASecret: TBytes; out AUsersID: Integer;
      out AExpiresAt: Int64): Boolean; static;
    /// Şu an, Unix saniyesi (UTC); token sürelerinin karşılaştırıldığı saat.
    class function UnixNow: Int64; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.JSON,
  System.DateUtils,
  uApiConsts,
  uApiCrypto;

const
  C_JWT_HEADER     = '{"alg":"HS256","typ":"JWT"}';
  C_JWT_ALGORITHM  = 'HS256';
  C_JWT_SEPARATOR  = '.';
  C_JWT_PART_COUNT = 3;
  C_MIN_SECRET     = 32;

class function TApiJwt.UnixNow: Int64;
begin
  Result := DateTimeToUnix(TTimeZone.Local.ToUniversalTime(Now), True);
end;

class function TApiJwt.TryReadToken(const AToken: string; const ASecret: TBytes; out AUsersID: Integer;
  out AExpiresAt: Int64): Boolean;
var
  LHeader: TJSONValue;
  LParts: TArray<string>;
  LPayload: TJSONValue;
  LSignature: TBytes;
begin
  Result     := False;
  AUsersID   := 0;
  AExpiresAt := 0;
  if Length(ASecret) < C_MIN_SECRET then
    Exit;
  LParts := Trim(AToken).Split([C_JWT_SEPARATOR]);
  if Length(LParts) <> C_JWT_PART_COUNT then
    Exit;
  try
    // İmza önce denetlenir; imzası tutmayan token'ın içeriği yorumlanmaz.
    LSignature := TApiCrypto.HmacSha256(TEncoding.ASCII.GetBytes(LParts[0] + C_JWT_SEPARATOR + LParts[1]), ASecret);
    if TApiCrypto.ConstantTimeEquals(LSignature, TApiCrypto.Base64UrlDecode(LParts[2])) then
    begin
      LHeader := TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(TApiCrypto.Base64UrlDecode(LParts[0])));
      try
        LPayload := TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(TApiCrypto.Base64UrlDecode(LParts[1])));
        try
          if (LHeader is TJSONObject) and (LPayload is TJSONObject) and
            (TJSONObject(LHeader).GetValue<string>('alg', '') = C_JWT_ALGORITHM) and
            (TJSONObject(LPayload).GetValue<string>('iss', '') = C_JWT_ISSUER) then
          begin
            AUsersID   := StrToIntDef(TJSONObject(LPayload).GetValue<string>('sub', ''), 0);
            AExpiresAt := TJSONObject(LPayload).GetValue<Int64>('exp', 0);
            Result     := (AUsersID > 0) and (AExpiresAt > UnixNow);
          end;
        finally
          LPayload.Free;
        end;
      finally
        LHeader.Free;
      end;
    end;
  except
    // Bozuk Base64 / JSON: token geçersizdir.
    on E: Exception do
      Result := False;
  end;
  if not Result then
  begin
    AUsersID   := 0;
    AExpiresAt := 0;
  end;
end;

class function TApiJwt.CreateToken(const AClaims: TApiJwtClaims; const ASecret: TBytes): string;
var
  LNow: Int64;
  LPayload: TJSONObject;
  LSigningInput: string;
begin
  if Length(ASecret) < 32 then
    raise EArgumentException.Create('JWT key must be at least 32 bytes');
  LNow     := UnixNow;
  LPayload := TJSONObject.Create;
  try
    LPayload.AddPair('iss', C_JWT_ISSUER);
    LPayload.AddPair('sub', IntToStr(AClaims.UsersID));
    LPayload.AddPair('login', AClaims.LoginName);
    LPayload.AddPair('name', AClaims.FullName);
    LPayload.AddPair('utype', TJSONNumber.Create(AClaims.UserType));
    LPayload.AddPair('level', TJSONNumber.Create(AClaims.LevelID));
    LPayload.AddPair(C_CLAIM_USER_GROUP, TJSONNumber.Create(AClaims.UserGroup));
    if AClaims.MustChange then
      LPayload.AddPair(C_CLAIM_MUST_CHANGE, TJSONNumber.Create(1));
    LPayload.AddPair('sid', AClaims.SessionId);
    LPayload.AddPair('iat', TJSONNumber.Create(LNow));
    LPayload.AddPair('exp', TJSONNumber.Create(LNow + AClaims.LifetimeSeconds));
    LPayload.AddPair('jti', TApiCrypto.BytesToHex(TApiCrypto.RandomBytes(16)));
    LSigningInput := TApiCrypto.Base64UrlEncode(TEncoding.UTF8.GetBytes(C_JWT_HEADER)) + '.' +
      TApiCrypto.Base64UrlEncode(TEncoding.UTF8.GetBytes(LPayload.ToJSON));
  finally
    LPayload.Free;
  end;
  Result := LSigningInput + '.' + TApiCrypto.Base64UrlEncode(
    TApiCrypto.HmacSha256(TEncoding.ASCII.GetBytes(LSigningInput), ASecret));
end;

end.
