unit uRealtimeHub;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  Sparkle.WebSocket,
  uApiSettings,
  uRealtimeTickets;

type
  /// Açık bir WebSocket bağlantısı. Gönderim REST istek thread'lerinden, okuma bağlantının kendi thread'inden
  /// yapılır; gönderimler FSendLock ile sıraya girer (aynı anda iki thread aynı sokete yazmaz).
  TRealtimeConnection = class
  strict private
    FSendLock: TCriticalSection;
    FSocket: IWebSocket;
  public
    UsersID: Integer;
    /// Token'ın bitişi (Unix saniyesi, UTC). Süresi dolan bağlantıya olay gönderilmez ve bağlantı kesilir;
    /// istemci yeni token ile yeniden bağlanır ya da açık bağlantıda {"type":"auth","token":"..."} gönderir.
    ExpiresAt: Int64;
    constructor Create(const ASocket: IWebSocket; AUsersID: Integer; AExpiresAt: Int64);
    destructor Destroy; override;
    procedure Send(const AText: string);
    /// Bağlantıyı hemen keser (kapanış el sıkışması beklenmez); okuma döngüsü sona erer.
    procedure Abort;
    property Socket: IWebSocket read FSocket;
  end;

  /// Anlık bildirim merkezi (İ3, 19.12.2026; kullanıcı kararı: Sparkle WebSocket, aynı port). Bağlantılar REST
  /// ile aynı http.sys adresine gelir: GET <BaseUrl>realtime/ws (Upgrade: websocket). TLS REST'in http.sys
  /// sertifika bağlamasından gelir (https -> wss); ayrı port, PEM dosyası ve OpenSSL DLL'i yoktur. İstek; istek
  /// logu, CORS, JWT ve istek sınırı middleware'lerinden geçer (uApiHost). Kimlik RealtimeServiceImp'te
  /// doğrulanır: masaüstü "Authorization: Bearer <token>", tarayıcı / mobil "?ticket=<bilet>".
  ///
  /// Kural (push / pull): soketten yalnızca OLAY gider ("şu konuşmada yeni mesaj var"); veri gitmez. İstemci
  /// olayı alınca veriyi REST ucundan çeker. Bağlantı koparsa veri kaybolmaz; yetki denetimi REST'tedir.
  ///
  /// Thread'ler: her bağlantı, kapanana kadar bir http.sys işçi thread'inde Serve içinde okunur. Bu yüzden
  /// bağlantı sayısı realtimeMaxConnections ile sınırlıdır (sunucu Windows iş parçacığı havuzunu kullanır; REST'e
  /// yer kalmalı).
  /// NotifyUsers REST thread'lerinden çağrılır; bağlantı listesine her erişim FLock ile korunur.
  TRealtimeHub = class
  strict private
    class var FInstance: TRealtimeHub;
    class var FInstanceLock: TCriticalSection;
    FActive: Integer;
    FConnections: TList<TRealtimeConnection>;
    FIdle: TEvent;
    FLock: TCriticalSection;
    FMaxConnections: Integer;
    FStopping: Boolean;
    FTickets: TRealtimeTicketStore;
    function Enter: Boolean;
    procedure Leave;
    function Register(AConnection: TRealtimeConnection): Boolean;
    procedure Unregister(AConnection: TRealtimeConnection);
    procedure ReceiveLoop(AConnection: TRealtimeConnection);
    procedure RenewToken(AConnection: TRealtimeConnection; const AMessage: string);
    procedure SendTo(const AUsers: TArray<Integer>; const AJson: string);
    class function AcquireInstance: TRealtimeHub; static;
  public
    class constructor Create;
    class destructor Destroy;
    constructor Create(ASettings: TApiSettings);
    destructor Destroy; override;
    /// realtimeEnabled ise merkezi kurar. Bağlantıları REST sunucusu kabul eder; burada port açılmaz.
    class procedure Start(ASettings: TApiSettings); static;
    /// Açık bağlantıları keser ve okuma döngülerinin bitmesini bekler. REST sunucusu durdurulmadan ÖNCE
    /// çağrılır: aksi halde http.sys sunucusu açık bağlantıları bekleyerek kapanmaz.
    class procedure Stop; static;
    class function IsRunning: Boolean; static;
    /// Tarayıcı / mobil istemci için tek kullanımlık bilet üretir (POST realtime/ticket). Merkez çalışmıyorsa
    /// ya da bekleyen bilet sınırı aşılmışsa ERealtimeTicket fırlatır.
    class function IssueTicket(AUsersID: Integer; ATokenExpiresAt: Int64): string; static;
    /// Bileti kullanır (tek seferlik). Geçersiz, süresi dolmuş ya da kullanılmışsa False.
    class function RedeemTicket(const ATicket: string; out AUsersID: Integer; out ATokenExpiresAt: Int64): Boolean; static;
    class function TicketLifetimeSeconds: Integer; static;
    /// Yer var mı (bağlantı sınırı). Upgrade'den önce sorulur; dolu ise istek 503 alır.
    class function HasRoom: Boolean; static;
    /// Yükseltilmiş bağlantıyı kaydeder ve kapanana kadar çağıran thread'de okur. Merkez çalışmıyorsa ya da
    /// sınır dolmuşsa bağlantıyı keser ve False döner.
    class function Serve(const ASocket: IWebSocket; AUsersID: Integer; ATokenExpiresAt: Int64): Boolean; static;
    /// AJson olayını, AUsers içindeki kullanıcıların açık bağlantılarına gönderir. Merkez çalışmıyorsa bir şey
    /// yapmaz; bir bağlantıya gönderilemezse diğerlerine devam eder. Exception fırlatmaz.
    class procedure NotifyUsers(const AUsers: TArray<Integer>; const AJson: string); static;
  end;

  /// REST tarafındaki kayıtların anlık olaylara çevrildiği yer. Olay gönderilememesi kaydı etkilemez: hatalar
  /// loglanır, çağırana exception dönmez.
  TRealtimeEvents = class
  strict private
    class function ChannelAudience(AConnection: TFDConnection; AChannelID: Integer): TArray<Integer>; static;
  public
    /// Konuşmaya yeni mesaj yazıldı: {"type":"message","channelId":..,"messageId":..,"senderId":..}
    class procedure MessagePosted(AConnection: TFDConnection; AChannelID: Integer; AMessageID: Int64;
      ASenderID: Integer); static;
    /// Konuşma açıldı, değişti (ad, üyeler) ya da silindi: {"type":"channel","channelId":..}. Alıcılar
    /// konuşmanın şimdiki dinleyicileri ile ABefore'un birleşimidir: çıkarılan üye ve silinen konuşmanın
    /// üyeleri (silmeden sonra dinleyici listesi boştur) de olayı alır.
    class procedure ChannelChanged(AConnection: TFDConnection; AChannelID: Integer;
      const ABefore: TArray<Integer> = nil); static;
    /// Değişiklikten önceki dinleyiciler (UPDATE / DELETE öncesi çağrılır). Merkez çalışmıyorsa ya da okuma
    /// hata verirse boş döner; exception fırlatmaz.
    class function AudienceBefore(AConnection: TFDConnection; AChannelID: Integer): TArray<Integer>; static;
  end;

implementation

uses
  System.Classes,
  System.JSON,
  FireDAC.Stan.Param,
  uApiJwt,
  uApiLog,
  uApiRuntime,
  uApiStoredProc;

const
  C_SCHEMA               = 'workspace';
  C_PROC_AUDIENCE        = 'GetChannelAudience';
  C_PARAM_CHANNEL_ID     = 'ChannelID';
  C_FIELD_TYPE           = 'type';
  C_FIELD_TOKEN          = 'token';
  C_FIELD_CHANNEL_ID     = 'channelId';
  C_FIELD_MESSAGE_ID     = 'messageId';
  C_FIELD_SENDER_ID      = 'senderId';
  C_TYPE_AUTH            = 'auth';
  C_TYPE_MESSAGE         = 'message';
  C_TYPE_CHANNEL         = 'channel';
  C_MAX_CLIENT_MESSAGE   = 8192;   // istemciden beklenen tek mesaj: token yenileme
  C_FRAME_BUFFER         = 4096;
  C_TICKET_LIFETIME      = 30;     // saniye; istemci bileti alır almaz bağlanır
  C_STOP_WAIT_MS         = 10000;  // Stop: okuma döngülerinin bitmesi için en çok bu kadar beklenir
  C_CLOSE_TOO_BIG        = 1009;   // RFC 6455: Message Too Big

{ TRealtimeConnection }

constructor TRealtimeConnection.Create(const ASocket: IWebSocket; AUsersID: Integer; AExpiresAt: Int64);
begin
  inherited Create;
  FSocket   := ASocket;
  UsersID   := AUsersID;
  ExpiresAt := AExpiresAt;
  FSendLock := TCriticalSection.Create;
end;

destructor TRealtimeConnection.Destroy;
begin
  FSocket := nil;
  FSendLock.Free;
  inherited Destroy;
end;

procedure TRealtimeConnection.Send(const AText: string);
begin
  FSendLock.Enter;
  try
    if FSocket.State = TWebSocketState.Open then
      FSocket.Send(AText);
  finally
    FSendLock.Leave;
  end;
end;

procedure TRealtimeConnection.Abort;
begin
  try
    FSocket.Abort;
  except
    on E: Exception do
      TApiLog.Debug('Realtime: abort failed: ' + E.ClassName + ': ' + E.Message);
  end;
end;

{ TRealtimeHub }

class constructor TRealtimeHub.Create;
begin
  FInstanceLock := TCriticalSection.Create;
end;

class destructor TRealtimeHub.Destroy;
begin
  Stop;
  FInstanceLock.Free;
end;

constructor TRealtimeHub.Create(ASettings: TApiSettings);
begin
  inherited Create;
  FMaxConnections := ASettings.RealtimeMaxConnections;
  FLock           := TCriticalSection.Create;
  FIdle           := TEvent.Create(nil, True, True, '');
  FConnections    := TList<TRealtimeConnection>.Create;
  FTickets        := TRealtimeTicketStore.Create(C_TICKET_LIFETIME);
end;

// Önce yeni girişler kapanır, sonra açık bağlantılar kesilir; okuma döngüleri (Serve) bitince nesne serbest
// kalır. Süre aşılırsa bağlantı listesi sızdırılmaz ama thread'ler bir sonraki okumada hata alıp çıkar.
destructor TRealtimeHub.Destroy;
var
  LConnection: TRealtimeConnection;
begin
  FLock.Enter;
  try
    FStopping := True;
    for LConnection in FConnections do
      LConnection.Abort;
  finally
    FLock.Leave;
  end;
  if FIdle.WaitFor(C_STOP_WAIT_MS) <> wrSignaled then
    TApiLog.Warn('Realtime: some connections did not close in time');
  FTickets.Free;
  FConnections.Free;
  FIdle.Free;
  FLock.Free;
  inherited Destroy;
end;

class procedure TRealtimeHub.Start(ASettings: TApiSettings);
begin
  if (ASettings = nil) or not ASettings.RealtimeEnabled then
    Exit;
  FInstanceLock.Enter;
  try
    if FInstance = nil then
      FInstance := TRealtimeHub.Create(ASettings);
  finally
    FInstanceLock.Leave;
  end;
end;

class procedure TRealtimeHub.Stop;
var
  LHub: TRealtimeHub;
begin
  if FInstanceLock = nil then
    Exit;
  FInstanceLock.Enter;
  try
    LHub      := FInstance;
    FInstance := nil;
  finally
    FInstanceLock.Leave;
  end;
  LHub.Free;
end;

class function TRealtimeHub.IsRunning: Boolean;
begin
  Result := FInstance <> nil;
end;

// Çalışan merkezi alır ve etkin kullanım sayacını artırır (Stop, sayaç sıfırlanana kadar bekler). Merkez
// yoksa ya da kapanıyorsa nil. Dönen nesne işi bitince Leave ile bırakılır.
class function TRealtimeHub.AcquireInstance: TRealtimeHub;
begin
  FInstanceLock.Enter;
  try
    Result := FInstance;
    if (Result <> nil) and not Result.Enter then
      Result := nil;
  finally
    FInstanceLock.Leave;
  end;
end;

function TRealtimeHub.Enter: Boolean;
begin
  FLock.Enter;
  try
    Result := not FStopping;
    if Result then
    begin
      Inc(FActive);
      FIdle.ResetEvent;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TRealtimeHub.Leave;
begin
  FLock.Enter;
  try
    Dec(FActive);
    if FActive = 0 then
      FIdle.SetEvent;
  finally
    FLock.Leave;
  end;
end;

class function TRealtimeHub.IssueTicket(AUsersID: Integer; ATokenExpiresAt: Int64): string;
var
  LHub: TRealtimeHub;
begin
  LHub := AcquireInstance;
  if LHub = nil then
    raise ERealtimeTicket.Create('Realtime server is not running');
  try
    Result := LHub.FTickets.Issue(AUsersID, ATokenExpiresAt, TApiJwt.UnixNow);
  finally
    LHub.Leave;
  end;
end;

class function TRealtimeHub.RedeemTicket(const ATicket: string; out AUsersID: Integer;
  out ATokenExpiresAt: Int64): Boolean;
var
  LHub: TRealtimeHub;
begin
  AUsersID        := 0;
  ATokenExpiresAt := 0;
  LHub := AcquireInstance;
  if LHub = nil then
    Exit(False);
  try
    Result := LHub.FTickets.Redeem(ATicket, TApiJwt.UnixNow, AUsersID, ATokenExpiresAt);
  finally
    LHub.Leave;
  end;
end;

class function TRealtimeHub.TicketLifetimeSeconds: Integer;
begin
  Result := C_TICKET_LIFETIME;
end;

class function TRealtimeHub.HasRoom: Boolean;
var
  LHub: TRealtimeHub;
begin
  LHub := AcquireInstance;
  if LHub = nil then
    Exit(False);
  try
    LHub.FLock.Enter;
    try
      Result := LHub.FConnections.Count < LHub.FMaxConnections;
    finally
      LHub.FLock.Leave;
    end;
  finally
    LHub.Leave;
  end;
end;

function TRealtimeHub.Register(AConnection: TRealtimeConnection): Boolean;
begin
  FLock.Enter;
  try
    Result := not FStopping and (FConnections.Count < FMaxConnections);
    if Result then
      FConnections.Add(AConnection);
  finally
    FLock.Leave;
  end;
end;

procedure TRealtimeHub.Unregister(AConnection: TRealtimeConnection);
begin
  FLock.Enter;
  try
    FConnections.Remove(AConnection);
  finally
    FLock.Leave;
  end;
end;

class function TRealtimeHub.Serve(const ASocket: IWebSocket; AUsersID: Integer; ATokenExpiresAt: Int64): Boolean;
var
  LConnection: TRealtimeConnection;
  LHub: TRealtimeHub;
begin
  Result := False;
  LHub   := AcquireInstance;
  if LHub = nil then
  begin
    ASocket.Abort;
    Exit;
  end;
  try
    LConnection := TRealtimeConnection.Create(ASocket, AUsersID, ATokenExpiresAt);
    try
      if not LHub.Register(LConnection) then
      begin
        TApiLog.Warn(Format('Realtime: connection limit reached; UsersID=%d refused', [AUsersID]));
        LConnection.Abort;
        Exit;
      end;
      Result := True;
      TApiLog.Info(Format('Realtime: connected. UsersID=%d', [AUsersID]));
      try
        LHub.ReceiveLoop(LConnection);
      finally
        LHub.Unregister(LConnection);
        TApiLog.Info(Format('Realtime: disconnected. UsersID=%d', [AUsersID]));
      end;
    finally
      LConnection.Free;
    end;
  finally
    LHub.Leave;
  end;
end;

// Bağlantı kapanana kadar istemci mesajlarını okur. Mesajlar çerçeve çerçeve okunur ve C_MAX_CLIENT_MESSAGE
// ile sınırlanır (büyük mesaj belleği doldurmasın); aşan bağlantı 1009 ile kapatılır. Okuma hatası (kopma,
// Abort) döngüyü bitirir.
procedure TRealtimeHub.ReceiveLoop(AConnection: TRealtimeConnection);
var
  LBuffer: TBytes;
  LMessage: TBytesStream;
  LResult: TWebSocketReceiveResult;
  LSocket: IWebSocket;
begin
  LSocket := AConnection.Socket;
  SetLength(LBuffer, C_FRAME_BUFFER);
  LMessage := TBytesStream.Create;
  try
    try
      while LSocket.State = TWebSocketState.Open do
      begin
        LResult := LSocket.ReceiveFrame(LBuffer[0], Length(LBuffer));
        case LResult.MessageType of
          TWebSocketMessageType.Close:
            begin
              if LSocket.State = TWebSocketState.CloseReceived then
                LSocket.SendClose(WebSocketStatusCodes.NormalClosure);
              Break;
            end;
          TWebSocketMessageType.Text, TWebSocketMessageType.Binary:
            begin
              if LMessage.Size + LResult.Count > C_MAX_CLIENT_MESSAGE then
              begin
                LSocket.Close(C_CLOSE_TOO_BIG);
                Break;
              end;
              if LResult.Count > 0 then
                LMessage.WriteBuffer(LBuffer[0], LResult.Count);
              if LResult.EndOfMessage then
              begin
                if LResult.MessageType = TWebSocketMessageType.Text then
                  RenewToken(AConnection, TEncoding.UTF8.GetString(LMessage.Bytes, 0, LMessage.Size));
                LMessage.Clear;
              end;
            end;
        end;
      end;
    except
      on E: Exception do
        // Ağ kopması ve Abort burada biter; olağan durumdur.
        TApiLog.Info(Format('Realtime: receive ended. UsersID=%d %s: %s',
          [AConnection.UsersID, E.ClassName, E.Message]));
    end;
  finally
    LMessage.Free;
  end;
end;

// İstemciden beklenen tek mesaj token yenilemedir: {"type":"auth","token":"..."}. Token aynı kullanıcıya
// aitse bağlantının süresi uzar; değilse mesaj yok sayılır. Diğer mesajlar yok sayılır.
procedure TRealtimeHub.RenewToken(AConnection: TRealtimeConnection; const AMessage: string);
var
  LExpiresAt: Int64;
  LJson: TJSONValue;
  LToken: string;
  LUsersID: Integer;
begin
  LToken := '';
  LJson  := TJSONObject.ParseJSONValue(AMessage);
  try
    if (LJson is TJSONObject) and (TJSONObject(LJson).GetValue<string>(C_FIELD_TYPE, '') = C_TYPE_AUTH) then
      LToken := TJSONObject(LJson).GetValue<string>(C_FIELD_TOKEN, '');
  finally
    LJson.Free;
  end;
  if (LToken <> '') and TApiJwt.TryReadToken(LToken, TApiRuntime.JwtSecret, LUsersID, LExpiresAt) and
    (LUsersID = AConnection.UsersID) then
  begin
    FLock.Enter;
    try
      AConnection.ExpiresAt := LExpiresAt;
    finally
      FLock.Leave;
    end;
    TApiLog.Debug(Format('Realtime: token renewed. UsersID=%d', [LUsersID]));
  end;
end;

class procedure TRealtimeHub.NotifyUsers(const AUsers: TArray<Integer>; const AJson: string);
var
  LHub: TRealtimeHub;
begin
  if Length(AUsers) = 0 then
    Exit;
  LHub := AcquireInstance;
  if LHub = nil then
    Exit;
  try
    try
      LHub.SendTo(AUsers, AJson);
    except
      on E: Exception do
        TApiLog.Warn('Realtime: event could not be sent: ' + E.ClassName + ': ' + E.Message);
    end;
  finally
    LHub.Leave;
  end;
end;

// Olayı alıcıların açık bağlantılarına yazar. Süresi dolmuş bağlantıya olay gitmez, bağlantı kesilir (istemci
// yeni token ile yeniden bağlanır). Bir bağlantıdaki hata diğerlerini etkilemez.
procedure TRealtimeHub.SendTo(const AUsers: TArray<Integer>; const AJson: string);
var
  LConnection: TRealtimeConnection;
  LCount: Integer;
  LExpired: Integer;
  LFailed: Integer;
  LNow: Int64;
  LSent: Integer;
  LTargets: TDictionary<Integer, Boolean>;
  LUser: Integer;
begin
  LNow     := TApiJwt.UnixNow;
  LSent    := 0;
  LExpired := 0;
  LFailed  := 0;
  LTargets := TDictionary<Integer, Boolean>.Create;
  try
    for LUser in AUsers do
      LTargets.AddOrSetValue(LUser, True);
    // Kilit gönderim boyunca tutulur: Unregister da bu kilidi aldığı için bağlantı gönderim sırasında
    // serbest kalamaz. Gönderim kısa bir olay metnidir.
    FLock.Enter;
    try
      LCount := FConnections.Count;
      for LConnection in FConnections do
      begin
        if not LTargets.ContainsKey(LConnection.UsersID) then
          Continue;
        try
          if LConnection.ExpiresAt > LNow then
          begin
            LConnection.Send(AJson);
            Inc(LSent);
          end
          else
          begin
            Inc(LExpired);
            LConnection.Abort;
          end;
        except
          on E: Exception do
          begin
            Inc(LFailed);
            TApiLog.Warn(Format('Realtime: send failed. UsersID=%d %s: %s',
              [LConnection.UsersID, E.ClassName, E.Message]));
          end;
        end;
      end;
    finally
      FLock.Leave;
    end;
  finally
    LTargets.Free;
  end;
  // Teşhis (logLevel = DEBUG): kaç bağlantıya gönderildi; süresi dolduğu için kesilen ya da hata veren var mı.
  TApiLog.Debug(Format('Realtime: event sent. Users=%d Connections=%d Sent=%d Expired=%d Failed=%d',
    [Length(AUsers), LCount, LSent, LExpired, LFailed]));
end;

{ TRealtimeEvents }

// Konuşmadaki olayın bildirileceği kullanıcılar ([workspace].[GetChannelAudience]).
class function TRealtimeEvents.ChannelAudience(AConnection: TFDConnection; AChannelID: Integer): TArray<Integer>;
var
  LList: TList<Integer>;
  LProc: TFDStoredProc;
begin
  LList := TList<Integer>.Create;
  try
    LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_AUDIENCE);
    try
      TApiStoredProc.Param(LProc, C_PARAM_CHANNEL_ID).Value := AChannelID;
      LProc.Open;
      while not LProc.Eof do
      begin
        LList.Add(LProc.Fields[0].AsInteger);
        LProc.Next;
      end;
    finally
      LProc.Free;
    end;
    Result := LList.ToArray;
  finally
    LList.Free;
  end;
end;

class procedure TRealtimeEvents.MessagePosted(AConnection: TFDConnection; AChannelID: Integer;
  AMessageID: Int64; ASenderID: Integer);
var
  LJson: TJSONObject;
begin
  if not TRealtimeHub.IsRunning or (AChannelID <= 0) then
    Exit;
  try
    LJson := TJSONObject.Create;
    try
      LJson.AddPair(C_FIELD_TYPE, C_TYPE_MESSAGE);
      LJson.AddPair(C_FIELD_CHANNEL_ID, TJSONNumber.Create(AChannelID));
      LJson.AddPair(C_FIELD_MESSAGE_ID, TJSONNumber.Create(AMessageID));
      LJson.AddPair(C_FIELD_SENDER_ID, TJSONNumber.Create(ASenderID));
      TRealtimeHub.NotifyUsers(ChannelAudience(AConnection, AChannelID), LJson.ToJSON);
    finally
      LJson.Free;
    end;
  except
    on E: Exception do
      TApiLog.Warn('Realtime: message event failed: ' + E.ClassName + ': ' + E.Message);
  end;
end;

class function TRealtimeEvents.AudienceBefore(AConnection: TFDConnection; AChannelID: Integer): TArray<Integer>;
begin
  Result := nil;
  if not TRealtimeHub.IsRunning or (AChannelID <= 0) then
    Exit;
  try
    Result := ChannelAudience(AConnection, AChannelID);
  except
    on E: Exception do
      TApiLog.Warn('Realtime: channel audience could not be read: ' + E.ClassName + ': ' + E.Message);
  end;
end;

class procedure TRealtimeEvents.ChannelChanged(AConnection: TFDConnection; AChannelID: Integer;
  const ABefore: TArray<Integer>);
var
  LJson: TJSONObject;
  LUser: Integer;
  LUsers: TList<Integer>;
begin
  if not TRealtimeHub.IsRunning or (AChannelID <= 0) then
    Exit;
  try
    LUsers := TList<Integer>.Create;
    LJson  := TJSONObject.Create;
    try
      LUsers.AddRange(ChannelAudience(AConnection, AChannelID));
      for LUser in ABefore do
        if not LUsers.Contains(LUser) then
          LUsers.Add(LUser);
      LJson.AddPair(C_FIELD_TYPE, C_TYPE_CHANNEL);
      LJson.AddPair(C_FIELD_CHANNEL_ID, TJSONNumber.Create(AChannelID));
      TRealtimeHub.NotifyUsers(LUsers.ToArray, LJson.ToJSON);
    finally
      LJson.Free;
      LUsers.Free;
    end;
  except
    on E: Exception do
      TApiLog.Warn('Realtime: channel event failed: ' + E.ClassName + ': ' + E.Message);
  end;
end;

end.
