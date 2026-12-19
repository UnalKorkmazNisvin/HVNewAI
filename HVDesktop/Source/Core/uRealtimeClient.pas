unit uRealtimeClient;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.ExtCtrls,
  VCL.TMSFNCWebSocketCommon,
  VCL.TMSFNCWebSocketClient,
  uApiClient;

type
  TRealtimeEventKind = (
    /// Bir konuşmaya yeni mesaj yazıldı (ChannelID, MessageID, SenderID dolu).
    rekMessage,
    /// Konuşma açıldı ya da değişti: ad, konu, üyeler (ChannelID dolu).
    rekChannel,
    /// Bağlantı kuruldu ya da koptuktan sonra yeniden kuruldu. Bağlantı yokken gelen olaylar kaybolmuş
    /// olabilir; ekranlar verilerini REST'ten yeniden çeker.
    rekConnected,
    /// Yerel olay (sunucudan gelmez): kullanıcı bu istemcide bir konuşmanın mesajlarını okudu; okunmamış
    /// sayacı yenilenir. Sohbet ve bildirim ekranları Publish ile yayar.
    rekRead,
    /// Kullanıcıya yeni bildirim yazıldı (hatırlatma, iş ataması ...); alan dolu değildir. Bildirim
    /// ekranı ve başlıktaki zil göstergesi yeniden okunur.
    rekNotification);

  TRealtimeEvent = record
    Kind: TRealtimeEventKind;
    ChannelID: Integer;
    MessageID: Int64;
    SenderID: Integer;
  end;

  TRealtimeHandler = reference to procedure(const AEvent: TRealtimeEvent);

  /// Sunucudaki anlık bildirim merkezine (HVApiService, uRealtimeHub) WebSocket bağlantısı.
  ///
  /// Push / pull: soketten yalnızca olay gelir ({"type":"message","channelId":..,"messageId":..}); ekran
  /// olayı alınca veriyi REST ucundan (entities/list) çeker. Bağlantı koparsa veri kaybolmaz: yeniden
  /// bağlanınca rekConnected olayı gider ve ekranlar listelerini tazeler.
  ///
  /// Adres: REST ile aynı sunucu ve port (http.sys), yol <BaseUrl>realtime/ws; REST https ise wss. Ayrı port,
  /// sertifika ya da güvenlik duvarı kuralı gerekmez.
  ///
  /// Kimlik: el sıkışmada "Authorization: Bearer <access token>" gönderilir (OnSendHandshake); sunucuda
  /// REST ile aynı JWT doğrulamasından geçer. Access token 15 dakikalıktır: istemci yenilenen token'ı açık bağlantıdan {"type":"auth","token":".."} ile bildirir;
  /// kullanıcı uzun süre istek yapmazsa token süresi dolmadan kendisi yeniler (EnsureFreshToken).
  ///
  /// Yeniden bağlanma: bağlantı kurulamazsa ya da koparsa 2, 5, 10, 30, 60 saniye arayla yeniden denenir.
  /// Sunucuda anlık bildirim kapalıysa (realtimeEnabled = false, 503) ya da bağlantı sınırı doluysa program
  /// bundan etkilenmez; yalnızca ekranlar kendiliğinden yenilenmez.
  ///
  /// Thread'ler: Connect bloklayan bir çağrıdır, arka plan görevinde yapılır. Kütüphanenin mesaj ve kopma
  /// olayları ana thread'e kuyruklanır (AutoSyncEvents); abonelere olaylar her zaman ana thread'de gelir.
  /// Kullanım:
  ///   TRealtimeClient.Start(FClient, FClient.BaseUrl);                    // girişten sonra
  ///   FHandle := TRealtimeClient.Subscribe(procedure(const AEvent: TRealtimeEvent) begin ... end);
  ///   TRealtimeClient.Unsubscribe(FHandle);                               // ekran kapanırken
  ///   TRealtimeClient.Stop;                                               // oturum kapanırken
  TRealtimeClient = class
  strict private
    class var FInstance: TRealtimeClient;
    class var FHandlers: TDictionary<Integer, TRealtimeHandler>;
    class var FNextHandle: Integer;
    FApi: THVApiClient;
    FConnected: Boolean;
    FConnecting: Boolean;
    FHost: string;
    FLastPing: TDateTime;
    /// Bağlantı görevinin kullandığı token; görev thread'inde yazılır, aynı thread'de (el sıkışma) okunur.
    FHandshakeToken: string;
    FNextAttempt: TDateTime;
    FPath: string;
    FPort: Integer;
    FRefreshing: Boolean;
    FRetryIndex: Integer;
    /// Sunucunun bildiği son token (el sıkışmada ya da "auth" mesajıyla gönderilen).
    FSentToken: string;
    FSocket: TTMSFNCWebSocketClient;
    FStopped: Boolean;
    FTimer: TTimer;
    FUseSSL: Boolean;
    constructor CreateConnection(AApi: THVApiClient; const AHost: string; APort: Integer; const APath: string;
      AUseSSL: Boolean);
    procedure ConnectDone(ASocket: TTMSFNCWebSocketClient; AActive: Boolean; const AError: string);
    procedure DropSocket;
    function NewSocket: TTMSFNCWebSocketClient;
    procedure ScheduleRetry;
    procedure SendPing;
    procedure SendToken;
    procedure Shutdown;
    procedure SocketDisconnect(Sender: TObject; AConnection: TTMSFNCWebSocketConnection);
    procedure SocketMessage(Sender: TObject; AConnection: TTMSFNCWebSocketConnection; const AMessage: string);
    procedure SocketSendHandshake(Sender: TObject; AHeaders: TStrings);
    procedure TimerTick(Sender: TObject);
    procedure TryConnect;
    procedure TryRenewToken;
    class procedure Notify(const AEvent: TRealtimeEvent); static;
  public
    class constructor Create;
    class destructor Destroy;
    /// Bağlantıyı başlatır. Adres REST adresinden (ABaseUrl) türer: aynı sunucu ve port, yol
    /// <ABaseUrl yolu>realtime/ws; REST https ise wss kullanılır. Önceki bağlantı kapatılır.
    class procedure Start(AApi: THVApiClient; const ABaseUrl: string); static;
    /// Bağlantıyı kapatır (oturum kapanırken, program kapanırken). Abonelikler kalır.
    class procedure Stop; static;
    class function Connected: Boolean; static;
    /// Olaylara abone olur; dönen numara Unsubscribe ile verilir. Olaylar ana thread'de gelir.
    class function Subscribe(const AHandler: TRealtimeHandler): Integer; static;
    class procedure Unsubscribe(AHandle: Integer); static;
    /// Aboneleri bu istemcide oluşan bir olaydan haberdar eder (ör. rekRead). Ana thread'den çağrılır.
    class procedure Publish(const AEvent: TRealtimeEvent); static;
  end;

implementation

uses
  System.JSON,
  System.Math,
  System.DateUtils,
  System.Threading,
  System.Net.URLClient,
  uClientLog;

const
  C_TIMER_INTERVAL_MS   = 2000;
  C_CONNECT_TIMEOUT_MS  = 5000;
  C_RETRY_SECONDS: array[0..4] of Integer = (2, 5, 10, 30, 60);
  // Token süresinin bitmesine bu kadar kala bağlantı kendisi yeniler (kullanıcı istek yapmıyorsa).
  C_RENEW_MARGIN_SEC    = 120;
  // Boşta bağlantı http.sys zaman aşımına (EntityBody / IdleConnection, varsayılan 120 sn) düşmesin ve kopuk
  // bağlantı fark edilsin diye bu aralıkla ping gönderilir; sunucu (Sparkle) pong ile yanıtlar.
  C_PING_SECONDS        = 30;
  C_SCHEME_HTTPS        = 'https';
  C_PORT_HTTP           = 80;
  C_PORT_HTTPS          = 443;
  C_REALTIME_ROUTE      = 'realtime/ws';
  C_HEADER_TOKEN        = 'Authorization: Bearer ';
  C_FIELD_TYPE          = 'type';
  C_FIELD_TOKEN         = 'token';
  C_FIELD_CHANNEL_ID    = 'channelId';
  C_FIELD_MESSAGE_ID    = 'messageId';
  C_FIELD_SENDER_ID     = 'senderId';
  C_TYPE_AUTH           = 'auth';
  C_TYPE_MESSAGE        = 'message';
  C_TYPE_CHANNEL        = 'channel';
  C_TYPE_NOTIFICATION   = 'notification';

{ TRealtimeClient }

class constructor TRealtimeClient.Create;
begin
  FHandlers := TDictionary<Integer, TRealtimeHandler>.Create;
end;

// Birim kapanışı. Gömülü formlar (TfrmModuleMain) Application ile, bu birimden sonra serbest kalabilir ve
// yıkıcılarında Unsubscribe çağırır: liste nil yapılır, Subscribe / Unsubscribe / Notify nil'e bakar.
class destructor TRealtimeClient.Destroy;
begin
  Stop;
  FreeAndNil(FHandlers);
end;

constructor TRealtimeClient.CreateConnection(AApi: THVApiClient; const AHost: string; APort: Integer;
  const APath: string; AUseSSL: Boolean);
begin
  inherited Create;
  FApi            := AApi;
  FHost           := AHost;
  FPort           := APort;
  FPath           := APath;
  FUseSSL         := AUseSSL;
  FNextAttempt    := Now;
  FTimer          := TTimer.Create(nil);
  FTimer.Interval := C_TIMER_INTERVAL_MS;
  FTimer.OnTimer  := TimerTick;
  FTimer.Enabled  := True;
end;

class procedure TRealtimeClient.Start(AApi: THVApiClient; const ABaseUrl: string);
var
  LPath: string;
  LPort: Integer;
  LSecure: Boolean;
  LUri: TURI;
  LValid: Boolean;
begin
  Stop;
  if (AApi = nil) or (Trim(ABaseUrl) = '') then
    Exit;
  LValid := True;
  try
    LUri := TURI.Create(ABaseUrl);
  except
    on E: Exception do
    begin
      LValid := False;
      TClientLog.Error('Realtime: server address could not be read: ' + E.Message);
    end;
  end;
  if LValid then
  begin
    LSecure := SameText(LUri.Scheme, C_SCHEME_HTTPS);
    LPort   := LUri.Port;
    if LPort <= 0 then
      LPort := IfThen(LSecure, C_PORT_HTTPS, C_PORT_HTTP);
    LPath := LUri.Path;
    if not LPath.EndsWith('/') then
      LPath := LPath + '/';
    FInstance := TRealtimeClient.CreateConnection(AApi, LUri.Host, LPort, LPath + C_REALTIME_ROUTE, LSecure);
    FInstance.TryConnect;
  end;
end;

class procedure TRealtimeClient.Stop;
begin
  if FInstance <> nil then
  begin
    FInstance.Shutdown;
    FInstance := nil;
  end;
end;

class function TRealtimeClient.Connected: Boolean;
begin
  Result := (FInstance <> nil) and FInstance.FConnected;
end;

class function TRealtimeClient.Subscribe(const AHandler: TRealtimeHandler): Integer;
begin
  Inc(FNextHandle);
  Result := FNextHandle;
  if FHandlers <> nil then
    FHandlers.Add(Result, AHandler);
end;

class procedure TRealtimeClient.Unsubscribe(AHandle: Integer);
begin
  if FHandlers <> nil then
    FHandlers.Remove(AHandle);
end;

class procedure TRealtimeClient.Publish(const AEvent: TRealtimeEvent);
begin
  Notify(AEvent);
end;

// Aboneler olay sırasında abonelikten çıkabilir; bu yüzden liste önce kopyalanır.
class procedure TRealtimeClient.Notify(const AEvent: TRealtimeEvent);
var
  LHandler: TRealtimeHandler;
  LHandlers: TArray<TRealtimeHandler>;
begin
  if FHandlers = nil then
    Exit;
  LHandlers := FHandlers.Values.ToArray;
  for LHandler in LHandlers do
  begin
    try
      LHandler(AEvent);
    except
      on E: Exception do
        TClientLog.Error('Realtime: event handler failed: ' + E.ClassName + ': ' + E.Message);
    end;
  end;
end;

// Kapatma: zamanlayıcı durur, soket kapanır. Bağlantı görevi sürüyorsa nesne görev bitince serbest kalır
// (ConnectDone); sürmüyorsa hemen.
procedure TRealtimeClient.Shutdown;
begin
  FStopped := True;
  FreeAndNil(FTimer);
  DropSocket;
  if not FConnecting and not FRefreshing then
    Free;
end;

function TRealtimeClient.NewSocket: TTMSFNCWebSocketClient;
begin
  Result := TTMSFNCWebSocketClient.Create(nil);
  Result.HostName          := FHost;
  Result.Port              := FPort;
  // Kütüphane PathName'i GET satırına olduğu gibi yazar; baştaki '/' zorunludur.
  Result.PathName          := '/' + FPath.TrimLeft(['/']);
  Result.UseSSL            := FUseSSL;
  Result.ConnectTimeout    := C_CONNECT_TIMEOUT_MS;
  Result.AutoSyncEvents    := True;
  Result.OnSendHandshake   := SocketSendHandshake;
  Result.OnMessageReceived := SocketMessage;
  Result.OnDisconnect      := SocketDisconnect;
end;

// Soketi bırakır. Kütüphanenin ana thread'e kuyrukladığı olaylar (kopma, mesaj) soketi kullanabileceği
// için soket hemen değil, kuyruktaki olaylardan sonra serbest bırakılır (ForceQueue sırayı korur).
procedure TRealtimeClient.DropSocket;
var
  LSocket: TTMSFNCWebSocketClient;
begin
  FConnected := False;
  LSocket    := FSocket;
  FSocket    := nil;
  if LSocket = nil then
    Exit;
  LSocket.OnMessageReceived := nil;
  LSocket.OnDisconnect      := nil;
  LSocket.OnSendHandshake   := nil;
  try
    if LSocket.Active then
      LSocket.Active := False;
  except
    on E: Exception do
      TClientLog.Info('Realtime: socket close failed: ' + E.ClassName);
  end;
  TThread.ForceQueue(nil,
    procedure
    begin
      LSocket.Free;
    end);
end;

// Bağlantı arka planda kurulur: token gerekirse önce yenilenir, sonra Connect (bloklar) çağrılır.
procedure TRealtimeClient.TryConnect;
var
  LApi: THVApiClient;
  LSelf: TRealtimeClient;
  LSocket: TTMSFNCWebSocketClient;
begin
  if FStopped or FConnecting or FConnected or not FApi.Session.IsAuthenticated then
    Exit;
  FConnecting := True;
  LSocket     := NewSocket;
  LApi        := FApi;
  LSelf       := Self;
  TTask.Run(
    procedure
    var
      LActive: Boolean;
      LError: string;
    begin
      LActive := False;
      LError  := '';
      try
        LApi.EnsureFreshToken(C_RENEW_MARGIN_SEC);
        LSelf.FHandshakeToken := LApi.Session.AccessToken;
        LSocket.Connect;
        LActive := LSocket.Active;
      except
        on E: Exception do
          LError := E.ClassName + ': ' + E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.ConnectDone(LSocket, LActive, LError);
        end);
    end);
end;

procedure TRealtimeClient.ConnectDone(ASocket: TTMSFNCWebSocketClient; AActive: Boolean; const AError: string);
var
  LEvent: TRealtimeEvent;
begin
  FConnecting := False;
  FSocket     := ASocket;
  if FStopped then
  begin
    // Bağlantı sürerken oturum kapandı: soket ve nesne bırakılır (Free en son yapılır).
    DropSocket;
    if not FRefreshing then
      Free;
  end
  else if not AActive then
  begin
    DropSocket;
    if AError <> '' then
      TClientLog.Info('Realtime: connection failed: ' + AError)
    else
      TClientLog.Info('Realtime: connection refused by the server.');
    ScheduleRetry;
  end
  else
  begin
    FConnected  := True;
    FLastPing   := Now;
    FSentToken  := FHandshakeToken;
    FRetryIndex := 0;
    TClientLog.Info(Format('Realtime: connected to %s:%d/%s', [FHost, FPort, FPath.TrimLeft(['/'])]));
    LEvent      := Default(TRealtimeEvent);
    LEvent.Kind := rekConnected;
    Notify(LEvent);
  end;
end;

procedure TRealtimeClient.ScheduleRetry;
begin
  FNextAttempt := IncSecond(Now, C_RETRY_SECONDS[Min(FRetryIndex, High(C_RETRY_SECONDS))]);
  if FRetryIndex < High(C_RETRY_SECONDS) then
    Inc(FRetryIndex);
end;

// Ana thread (AutoSyncEvents): sunucu bağlantıyı kapattı ya da ağ koptu.
procedure TRealtimeClient.SocketDisconnect(Sender: TObject; AConnection: TTMSFNCWebSocketConnection);
begin
  if FStopped or (Sender <> FSocket) then
    Exit;
  TClientLog.Info('Realtime: disconnected.');
  DropSocket;
  ScheduleRetry;
end;

// Bağlantı görevinin thread'inde, el sıkışma isteği gönderilmeden hemen önce çağrılır.
procedure TRealtimeClient.SocketSendHandshake(Sender: TObject; AHeaders: TStrings);
begin
  if FHandshakeToken <> '' then
    AHeaders.Add(C_HEADER_TOKEN + FHandshakeToken);
end;

// Ana thread (AutoSyncEvents). Tanınmayan mesajlar yok sayılır; içerik loglanmaz.
procedure TRealtimeClient.SocketMessage(Sender: TObject; AConnection: TTMSFNCWebSocketConnection;
  const AMessage: string);
var
  LEvent: TRealtimeEvent;
  LJson: TJSONValue;
  LKnown: Boolean;
  LType: string;
begin
  if FStopped then
    Exit;
  LKnown := False;
  LEvent := Default(TRealtimeEvent);
  LJson  := TJSONObject.ParseJSONValue(AMessage);
  try
    if LJson is TJSONObject then
    begin
      LType            := TJSONObject(LJson).GetValue<string>(C_FIELD_TYPE, '');
      LEvent.ChannelID := TJSONObject(LJson).GetValue<Integer>(C_FIELD_CHANNEL_ID, 0);
      LEvent.MessageID := TJSONObject(LJson).GetValue<Int64>(C_FIELD_MESSAGE_ID, 0);
      LEvent.SenderID  := TJSONObject(LJson).GetValue<Integer>(C_FIELD_SENDER_ID, 0);
      if LType = C_TYPE_MESSAGE then
      begin
        LEvent.Kind := rekMessage;
        LKnown      := True;
      end
      else if LType = C_TYPE_CHANNEL then
      begin
        LEvent.Kind := rekChannel;
        LKnown      := True;
      end
      else if LType = C_TYPE_NOTIFICATION then
      begin
        LEvent.Kind := rekNotification;
        LKnown      := True;
      end;
    end;
  finally
    LJson.Free;
  end;
  if LKnown then
    Notify(LEvent);
end;

// Yenilenen access token açık bağlantıdan sunucuya bildirilir (bağlantının süresi uzar).
procedure TRealtimeClient.SendToken;
var
  LJson: TJSONObject;
  LToken: string;
begin
  LToken := FApi.Session.AccessToken;
  if not FConnected or (FSocket = nil) or (LToken = '') or (LToken = FSentToken) then
    Exit;
  LJson := TJSONObject.Create;
  try
    LJson.AddPair(C_FIELD_TYPE, C_TYPE_AUTH);
    LJson.AddPair(C_FIELD_TOKEN, LToken);
    try
      FSocket.Send(LJson.ToJSON);
      FSentToken := LToken;
    except
      on E: Exception do
      begin
        TClientLog.Info('Realtime: token could not be sent: ' + E.ClassName);
        DropSocket;
        ScheduleRetry;
      end;
    end;
  finally
    LJson.Free;
  end;
end;

procedure TRealtimeClient.SendPing;
begin
  if not FConnected or (FSocket = nil) or (Now < IncSecond(FLastPing, C_PING_SECONDS)) then
    Exit;
  FLastPing := Now;
  try
    FSocket.Ping('hv');
  except
    on E: Exception do
    begin
      TClientLog.Info('Realtime: ping failed: ' + E.ClassName);
      DropSocket;
      ScheduleRetry;
    end;
  end;
end;

// Kullanıcı uzun süre istek yapmazsa token bağlantı açıkken dolmasın diye arka planda yenilenir.
procedure TRealtimeClient.TryRenewToken;
var
  LApi: THVApiClient;
  LSelf: TRealtimeClient;
begin
  if FRefreshing or not FConnected or not FApi.Session.IsAuthenticated or
    (Now < IncSecond(FApi.Session.ExpiresAt, -C_RENEW_MARGIN_SEC)) then
    Exit;
  FRefreshing := True;
  LApi        := FApi;
  LSelf       := Self;
  TTask.Run(
    procedure
    var
      LError: string;
    begin
      LError := '';
      try
        LApi.EnsureFreshToken(C_RENEW_MARGIN_SEC);
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          LSelf.FRefreshing := False;
          if LSelf.FStopped then
          begin
            if not LSelf.FConnecting then
              LSelf.Free;
          end
          else
          begin
            if LError <> '' then
              TClientLog.Info('Realtime: token could not be renewed: ' + LError);
            LSelf.SendToken;
          end;
        end);
    end);
end;

procedure TRealtimeClient.TimerTick(Sender: TObject);
begin
  if FStopped then
    Exit;
  if FConnected then
  begin
    SendToken;
    SendPing;
    TryRenewToken;
  end
  else if not FConnecting and (Now >= FNextAttempt) then
    TryConnect;
end;

end.
