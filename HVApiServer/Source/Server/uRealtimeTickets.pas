unit uRealtimeTickets;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections;

type
  ERealtimeTicket = class(Exception);

  /// Tarayıcı ve mobil istemciler için tek kullanımlık WebSocket bileti. Tarayıcı WebSocket el sıkışmasına
  /// özel başlık (X-HV-Token) ekleyemez; access token'ı adrese (query) yazmak da token'ın proxy ve sunucu
  /// loglarına düşmesine yol açar. Bunun yerine istemci önce REST'ten (POST realtime/ticket, [Authorize])
  /// kısa ömürlü bir bilet alır ve "wss://sunucu:port/hv/realtime?ticket=<bilet>" ile bağlanır.
  ///
  /// Kurallar: bilet rastgele 32 bayttır (hex), en çok ALifetimeSeconds saniye geçerlidir ve yalnızca bir kez
  /// kullanılır (Redeem bileti siler). Bellekte biletin kendisi değil SHA-256 özeti tutulur. Bilet ve özeti
  /// loglanmaz. Sunucu yeniden başlarsa bekleyen biletler geçersiz olur; istemci yeni bilet alır.
  ///
  /// Thread'ler: Issue REST istek thread'lerinden, Redeem WebSocket bağlantı thread'lerinden çağrılır; her
  /// erişim FLock ile korunur. Saat parametre olarak verilir (ANow, Unix saniyesi, UTC) ki test edilebilsin.
  TRealtimeTicketStore = class
  strict private
    type
      TTicketInfo = record
        UsersID: Integer;
        TokenExpiresAt: Int64;
        ValidUntil: Int64;
      end;
    var
      FLifetimeSeconds: Integer;
      FLock: TCriticalSection;
      FMaxTickets: Integer;
      FTickets: TDictionary<string, TTicketInfo>;
    class function TicketKey(const ATicket: string): string; static;
    procedure PurgeExpired(ANow: Int64);
  public
    constructor Create(ALifetimeSeconds: Integer = 30; AMaxTickets: Integer = 10000);
    destructor Destroy; override;
    /// Yeni bilet üretir. ATokenExpiresAt, bileti isteyen access token'ın bitişidir; bağlantı oturumu bu
    /// süreyle açılır (sonrası için istemci soket üzerinden {"type":"auth","token":"..."} gönderir).
    /// Bekleyen bilet sayısı sınırı aşılırsa ERealtimeTicket fırlatır.
    function Issue(AUsersID: Integer; ATokenExpiresAt, ANow: Int64): string;
    /// Bileti doğrular ve siler. Bilinmeyen, kullanılmış ya da süresi geçmiş bilette False döner.
    function Redeem(const ATicket: string; ANow: Int64; out AUsersID: Integer; out ATokenExpiresAt: Int64): Boolean;
    /// Bekleyen (süresi geçmemiş) bilet sayısı.
    function PendingCount(ANow: Int64): Integer;
    /// El sıkışma adresinin query bölümünden (ör. "ticket=abc&x=1") "ticket" değerini döndürür; yoksa boş.
    class function TicketFromQuery(const AQuery: string): string; static;
    property LifetimeSeconds: Integer read FLifetimeSeconds;
  end;

implementation

uses
  uApiCrypto;

const
  C_TICKET_BYTES   = 32;
  C_TICKET_PARAM   = 'ticket';
  C_MAX_TICKET_LEN = 128;

{ TRealtimeTicketStore }

constructor TRealtimeTicketStore.Create(ALifetimeSeconds: Integer; AMaxTickets: Integer);
begin
  inherited Create;
  if ALifetimeSeconds < 1 then
    raise ERealtimeTicket.Create('Ticket lifetime must be at least 1 second');
  if AMaxTickets < 1 then
    raise ERealtimeTicket.Create('Ticket limit must be at least 1');
  FLifetimeSeconds := ALifetimeSeconds;
  FMaxTickets      := AMaxTickets;
  FLock            := TCriticalSection.Create;
  FTickets         := TDictionary<string, TTicketInfo>.Create;
end;

destructor TRealtimeTicketStore.Destroy;
begin
  FTickets.Free;
  FLock.Free;
  inherited;
end;

class function TRealtimeTicketStore.TicketKey(const ATicket: string): string;
begin
  Result := TApiCrypto.BytesToHex(TApiCrypto.Sha256(TEncoding.UTF8.GetBytes(ATicket)));
end;

// Kilit altında çağrılır.
procedure TRealtimeTicketStore.PurgeExpired(ANow: Int64);
var
  LExpired: TList<string>;
  LKey: string;
  LPair: TPair<string, TTicketInfo>;
begin
  LExpired := TList<string>.Create;
  try
    for LPair in FTickets do
    begin
      if LPair.Value.ValidUntil < ANow then
        LExpired.Add(LPair.Key);
    end;
    for LKey in LExpired do
      FTickets.Remove(LKey);
  finally
    LExpired.Free;
  end;
end;

function TRealtimeTicketStore.Issue(AUsersID: Integer; ATokenExpiresAt, ANow: Int64): string;
var
  LInfo: TTicketInfo;
begin
  if AUsersID <= 0 then
    raise ERealtimeTicket.Create('Invalid user');
  Result              := TApiCrypto.BytesToHex(TApiCrypto.RandomBytes(C_TICKET_BYTES));
  LInfo.UsersID        := AUsersID;
  LInfo.TokenExpiresAt := ATokenExpiresAt;
  LInfo.ValidUntil     := ANow + FLifetimeSeconds;
  // Bilet, token'dan uzun yaşamasın.
  if (ATokenExpiresAt > 0) and (LInfo.ValidUntil > ATokenExpiresAt) then
    LInfo.ValidUntil := ATokenExpiresAt;
  FLock.Enter;
  try
    if FTickets.Count >= FMaxTickets then
      PurgeExpired(ANow);
    if FTickets.Count >= FMaxTickets then
      raise ERealtimeTicket.Create('Too many pending realtime tickets');
    FTickets.AddOrSetValue(TicketKey(Result), LInfo);
  finally
    FLock.Leave;
  end;
end;

function TRealtimeTicketStore.Redeem(const ATicket: string; ANow: Int64; out AUsersID: Integer;
  out ATokenExpiresAt: Int64): Boolean;
var
  LInfo: TTicketInfo;
  LKey: string;
begin
  Result          := False;
  AUsersID        := 0;
  ATokenExpiresAt := 0;
  if (ATicket = '') or (Length(ATicket) > C_MAX_TICKET_LEN) then
    Exit;
  LKey := TicketKey(ATicket);
  FLock.Enter;
  try
    if not FTickets.TryGetValue(LKey, LInfo) then
      Exit;
    // Tek kullanımlık: süresi geçmiş olsa da bilet silinir.
    FTickets.Remove(LKey);
  finally
    FLock.Leave;
  end;
  if LInfo.ValidUntil < ANow then
    Exit;
  AUsersID        := LInfo.UsersID;
  ATokenExpiresAt := LInfo.TokenExpiresAt;
  Result          := True;
end;

function TRealtimeTicketStore.PendingCount(ANow: Int64): Integer;
begin
  FLock.Enter;
  try
    PurgeExpired(ANow);
    Result := FTickets.Count;
  finally
    FLock.Leave;
  end;
end;

class function TRealtimeTicketStore.TicketFromQuery(const AQuery: string): string;
var
  LName: string;
  LPair: string;
  LPos: Integer;
  LQuery: string;
begin
  Result := '';
  LQuery := AQuery;
  if LQuery.StartsWith('?') then
    LQuery := Copy(LQuery, 2, MaxInt);
  for LPair in LQuery.Split(['&']) do
  begin
    LPos := Pos('=', LPair);
    if LPos > 0 then
      LName := Copy(LPair, 1, LPos - 1)
    else
      LName := LPair;
    if SameText(LName, C_TICKET_PARAM) and (LPos > 0) then
      Exit(Trim(Copy(LPair, LPos + 1, MaxInt)));
  end;
end;

end.
