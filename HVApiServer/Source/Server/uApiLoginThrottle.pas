unit uApiLoginThrottle;

interface

uses
  System.SysUtils,
  uApiRateLimit;

type
  /// Parola denemesini yavaşlatır. Hesap kilidi tek hesaba yapılan denemeyi durdurur; bu sınıf aynı parolanın çok
  /// hesapta ve tek adresten çok hesapta denenmesini durdurur. Yalnızca başarısız girişler sayılır.
  /// Parola saklanmaz: anahtarı, süreç başlarken üretilen rastgele anahtarla HMAC'idir. Süreçte bir tane kullanılır.
  TApiLoginThrottle = class
  strict private
    class var FShared: TApiLoginThrottle;
    var
      FByIp: TApiRateCounter;
      FByPassword: TApiRateCounter;
      FKey: TBytes;
      FLinks: TApiRateCounter;
    function PasswordKey(const APassword: string): string;
  public const
    C_WINDOW_MS             = 15 * 60 * 1000;
    C_FAILURES_PER_IP       = 30;
    C_FAILURES_PER_PASSWORD = 10;
    C_LINK_WINDOW_MS        = 60 * 60 * 1000;
    C_LINKS_PER_IP          = 10;
  public
    class constructor Create;
    class destructor Destroy;
    constructor Create;
    destructor Destroy; override;
    /// Denemeyi baştan sayar (aynı anda gelen istekler sınırı aşamasın). False: parolaya bakılmadan reddedilir.
    function TryLogin(const AIp: string; const APassword: string; ANowMs: UInt64): Boolean;
    /// Sayılan denemeyi geri alır: giriş başarılıydı ya da sunucu hatası oldu.
    procedure Forget(const AIp: string; const APassword: string);
    /// Parola bağlantısı isteği; IP başına saatte C_LINKS_PER_IP. Adres başına sınır veritabanındadır (Sql\137).
    function TryLink(const AIp: string; ANowMs: UInt64): Boolean;
    class property Shared: TApiLoginThrottle read FShared;
  end;

implementation

uses
  uApiCrypto,
  uApiLog;

const
  C_KEY_LENGTH = 32;

class constructor TApiLoginThrottle.Create;
begin
  FShared := TApiLoginThrottle.Create;
end;

class destructor TApiLoginThrottle.Destroy;
begin
  FreeAndNil(FShared);
end;

constructor TApiLoginThrottle.Create;
begin
  inherited Create;
  FKey        := TApiCrypto.RandomBytes(C_KEY_LENGTH);
  FByIp       := TApiRateCounter.Create(C_FAILURES_PER_IP, C_WINDOW_MS);
  FByPassword := TApiRateCounter.Create(C_FAILURES_PER_PASSWORD, C_WINDOW_MS);
  FLinks      := TApiRateCounter.Create(C_LINKS_PER_IP, C_LINK_WINDOW_MS);
end;

destructor TApiLoginThrottle.Destroy;
begin
  FLinks.Free;
  FByPassword.Free;
  FByIp.Free;
  inherited;
end;

function TApiLoginThrottle.PasswordKey(const APassword: string): string;
begin
  Result := TApiCrypto.BytesToHex(TApiCrypto.HmacSha256(TEncoding.UTF8.GetBytes(APassword), FKey));
end;

function TApiLoginThrottle.TryLogin(const AIp: string; const APassword: string; ANowMs: UInt64): Boolean;
var
  LIsFirst: Boolean;
  LRetry: UInt64;
begin
  Result := FByIp.TryAcquire(AIp, ANowMs, LRetry, LIsFirst);
  if not Result then
  begin
    if LIsFirst then
      TApiLog.Warn('Sign-in slowed down: too many failures from one address. IP=' + AIp);
    Exit;
  end;
  Result := FByPassword.TryAcquire(PasswordKey(APassword), ANowMs, LRetry, LIsFirst);
  if not Result and LIsFirst then
    TApiLog.Warn('Sign-in slowed down: one password is being tried repeatedly. Last IP=' + AIp);
end;

procedure TApiLoginThrottle.Forget(const AIp: string; const APassword: string);
begin
  FByIp.Release(AIp);
  FByPassword.Release(PasswordKey(APassword));
end;

function TApiLoginThrottle.TryLink(const AIp: string; ANowMs: UInt64): Boolean;
var
  LIsFirst: Boolean;
  LRetry: UInt64;
begin
  Result := FLinks.TryAcquire(AIp, ANowMs, LRetry, LIsFirst);
  if not Result and LIsFirst then
    TApiLog.Warn('Portal password links: too many requests from one address. IP=' + AIp);
end;

end.
