unit RealtimeService;

interface

uses
  XData.Service.Common,
  XData.Security.Attributes;

type
  TRealtimeTicket = class
  strict private
    FTicket: string;
    FExpiresIn: Integer;
    FPort: Integer;
    FPath: string;
  public
    /// Tek kullanımlık bilet; bağlantı adresine "?ticket=<bilet>" olarak eklenir.
    property Ticket: string read FTicket write FTicket;
    /// Biletin geçerlilik süresi (saniye).
    property ExpiresIn: Integer read FExpiresIn write FExpiresIn;
    /// WebSocket portu: REST ile aynıdır (İ3). İstemci REST adresinin portunu kullanabilir.
    property Port: Integer read FPort write FPort;
    /// WebSocket yolu (ör. /hv/api/realtime/ws).
    property Path: string read FPath write FPath;
  end;

  /// Anlık bildirimler (WebSocket). Bağlantı REST ile aynı adresten açılır (İ3, 19.12.2026):
  ///   GET realtime/ws  (Upgrade: websocket)
  ///     - masaüstü: "Authorization: Bearer <access token>"
  ///     - tarayıcı / mobil: önce POST realtime/ticket, sonra "realtime/ws?ticket=<bilet>". İstek Origin taşıyorsa
  ///       kaynak "corsOrigins" listesinde olmalıdır.
  ///   Hatalar: 400 WebSocket isteği değil, 401 kimlik / bilet geçersiz, 403 kaynak izinli değil,
  ///   503 anlık bildirim kapalı ya da bağlantı sınırı dolu.
  /// POST realtime/ticket -> {"Ticket": "...", "ExpiresIn": 30, "Port": 2301, "Path": "/hv/api/realtime/ws"}.
  [ServiceContract]
  [Route('realtime')]
  IRealtimeService = interface(IInvokable)
    ['{6F1E2B7A-3C4D-4E8F-9A0B-1C2D3E4F5A6B}']
    [Authorize]
    [HttpPost, Route('ticket')]
    function CreateTicket: TRealtimeTicket;
    /// Kimlik burada doğrulanır ([Authorize] yok: tarayıcı bilet ile gelir, token taşımaz).
    [HttpGet, Route('ws')]
    procedure Connect;
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(IRealtimeService));

end.
