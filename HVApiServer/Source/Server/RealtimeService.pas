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
    /// Tek kullanımlık bilet; el sıkışma adresine "?ticket=<bilet>" olarak eklenir.
    property Ticket: string read FTicket write FTicket;
    /// Biletin geçerlilik süresi (saniye).
    property ExpiresIn: Integer read FExpiresIn write FExpiresIn;
    /// WebSocket portu (settings.json: "realtimePort").
    property Port: Integer read FPort write FPort;
    /// WebSocket yolu (ör. /hv/realtime).
    property Path: string read FPath write FPath;
  end;

  /// Anlık bildirim (WebSocket) bileti. Tarayıcı ve mobil istemci bağlanmadan önce buradan bilet alır:
  /// POST realtime/ticket -> {"Ticket": "...", "ExpiresIn": 30, "Port": 2302, "Path": "/hv/realtime"}.
  /// Masaüstü istemci X-HV-Token başlığını kullanmaya devam eder. Anlık bildirim kapalıysa 503 döner.
  [ServiceContract]
  [Route('realtime')]
  IRealtimeService = interface(IInvokable)
    ['{6F1E2B7A-3C4D-4E8F-9A0B-1C2D3E4F5A6B}']
    [Authorize]
    [HttpPost, Route('ticket')]
    function CreateTicket: TRealtimeTicket;
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(IRealtimeService));

end.
