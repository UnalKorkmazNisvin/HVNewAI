unit uRealtimeHub;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  IdServerIOHandler,
  VCL.TMSFNCWebSocketCommon,
  VCL.TMSFNCWebSocketServer,
  uApiSettings,
  uRealtimeTickets;

type
  /// Bir WebSocket bağlantısının oturumu (bağlantının UserData nesnesi; bağlantıyla birlikte serbest kalır).
  TRealtimeSession = class
  public
    UsersID: Integer;
    /// Token'ın bitişi (Unix saniyesi, UTC). Süresi dolan bağlantıya olay gönderilmez ve bağlantı kapatılır;
    /// istemci yeni token ile yeniden bağlanır ya da açık bağlantıda {"type":"auth","token":"..."} gönderir.
    ExpiresAt: Int64;
  end;

  /// Anlık bildirim merkezi (WebSocket sunucusu, TMS FNC WebSocket). REST servisiyle aynı süreçte, ayrı bir
  /// portta çalışır (ayar: realtimePort).
  ///
  /// Kural (push / pull): soketten yalnızca OLAY gider ("şu konuşmada yeni mesaj var"); veri gitmez. İstemci
  /// olayı alınca veriyi REST ucundan çeker. Bu yüzden bağlantı koparsa veri kaybolmaz ve yetki denetimi
  /// yalnızca REST tarafındadır.
  ///
  /// Kimlik, iki yoldan biriyle:
  ///  1. Masaüstü: el sıkışmada "X-HV-Token: <access token>" başlığı. Authorization başlığı kullanılmaz:
  ///     kütüphanenin altındaki Indy HTTP sunucusu Basic dışındaki şemaları (Bearer) isteği bizim koda
  ///     iletmeden reddeder. Token TApiJwt.TryReadToken ile doğrulanır.
  ///  2. Tarayıcı / mobil: başlık eklenemediği için "?ticket=<bilet>" (POST realtime/ticket ile alınan tek
  ///     kullanımlık bilet, TRealtimeTicketStore). İstek Origin başlığı taşıyorsa (tarayıcı) kaynak
  ///     "corsOrigins" listesinde olmalıdır; başka sitelerin sayfaları bilet çalsa da bağlanamaz.
  /// Geçersizse bağlantı reddedilir. Token, bilet ve olay içeriği loglanmaz.
  ///
  /// TLS: "realtimeCertificateFile" ve "realtimeKeyFile" (PEM) verilirse bağlantı wss olur; yalnızca TLS 1.2
  /// kabul edilir. Indy OpenSSL DLL'lerini (libeay32.dll, ssleay32.dll) exe klasöründe bekler.
  ///
  /// Thread'ler: kütüphanenin olayları bağlantının kendi thread'inde çalışır (AutoSyncEvents kapalı: serviste
  /// ana thread mesaj döngüsü yoktur); NotifyUsers REST istek thread'lerinden çağrılır. Bağlantı listesine her
  /// erişim FLock ile korunur. Kütüphane bağlantıyı OnDisconnect'ten SONRA serbest bıraktığı için, listeden
  /// çıkarma kilit altında yapıldığında gönderim sırasında bağlantı yok olmaz.
  TRealtimeHub = class
  strict private
    class var FInstance: TRealtimeHub;
    FCertificateFile: string;
    FConnections: TList<TTMSFNCWebSocketServerConnection>;
    FKeyFile: string;
    FLock: TCriticalSection;
    FOrigins: TArray<string>;
    FPort: Integer;
    FRootCertificateFile: string;
    FServer: TTMSFNCWebSocketServer;
    FTickets: TRealtimeTicketStore;
    function ReadTicket(AConnection: TTMSFNCWebSocketConnection): string;
    function ReadToken(AConnection: TTMSFNCWebSocketConnection): string;
    procedure ServerCreateIOHandler(Sender: TObject; var AIOHandler: TIdServerIOHandler);
    procedure SendTo(const AUsers: TArray<Integer>; const AJson: string);
    procedure ServerAllow(Sender: TObject; AConnection: TTMSFNCWebSocketServerConnection; var AAllow: Boolean);
    procedure ServerDisconnect(Sender: TObject; AConnection: TTMSFNCWebSocketConnection);
    procedure ServerHandshakeSent(Sender: TObject; AConnection: TTMSFNCWebSocketServerConnection);
    procedure ServerMessage(Sender: TObject; AConnection: TTMSFNCWebSocketConnection; const AMessage: string);
  public
    constructor Create(ASettings: TApiSettings);
    destructor Destroy; override;
    /// Sunucuyu başlatır (RealtimePort <= 0 ise başlatmaz). Port dinlenemezse exception fırlatır.
    class procedure Start(ASettings: TApiSettings); static;
    class procedure Stop; static;
    class function IsRunning: Boolean; static;
    /// True ise bağlantılar wss (TLS) ile kabul edilir.
    class function IsSecure: Boolean; static;
    /// Tarayıcı / mobil istemci için tek kullanımlık bilet üretir (POST realtime/ticket). Sunucu çalışmıyorsa
    /// ya da bekleyen bilet sınırı aşılmışsa ERealtimeTicket fırlatır.
    class function IssueTicket(AUsersID: Integer; ATokenExpiresAt: Int64): string; static;
    class function TicketLifetimeSeconds: Integer; static;
    class function Port: Integer; static;
    /// İstemcinin bağlanacağı yol, '/' ile başlar (ör. /hv/realtime).
    class function PathName: string; static;
    /// AJson olayını, AUsers içindeki kullanıcıların açık bağlantılarına gönderir. Sunucu çalışmıyorsa bir şey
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
    /// Konuşma açıldı ya da değişti (ad, üyeler): {"type":"channel","channelId":..}
    class procedure ChannelChanged(AConnection: TFDConnection; AChannelID: Integer); static;
  end;

implementation

uses
  System.JSON,
  FireDAC.Stan.Param,
  IdSSLOpenSSL,
  uApiCors,
  uApiJwt,
  uApiLog,
  uApiRuntime,
  uApiStoredProc;

const
  C_HEADER_TOKEN         = 'X-HV-Token';
  C_PATH_NAME            = 'hv/realtime';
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
  C_TICKET_LIFETIME      = 30;     // saniye; istemci bileti alır almaz bağlanır

{ TRealtimeHub }

constructor TRealtimeHub.Create(ASettings: TApiSettings);
begin
  inherited Create;
  FPort                := ASettings.RealtimePort;
  FOrigins             := TApiCorsMiddleware.SplitOrigins(ASettings.CorsOrigins);
  FCertificateFile     := Trim(ASettings.RealtimeCertificateFile);
  FKeyFile             := Trim(ASettings.RealtimeKeyFile);
  FRootCertificateFile := Trim(ASettings.RealtimeRootCertificateFile);
  FLock        := TCriticalSection.Create;
  FConnections := TList<TTMSFNCWebSocketServerConnection>.Create;
  FTickets     := TRealtimeTicketStore.Create(C_TICKET_LIFETIME);
  FServer      := TTMSFNCWebSocketServer.Create(nil);
  FServer.AutoSyncEvents          := False;
  FServer.Port                    := FPort;
  if FCertificateFile <> '' then
  begin
    // Kütüphanenin varsayılan SSL ayarı SSLv2/SSLv3/TLS 1.0'a da izin verir; işleyici burada kurulur.
    FServer.OnCreateIOHandler   := ServerCreateIOHandler;
    FServer.CertificateFile     := FCertificateFile;
    FServer.CertificateKeyFile  := FKeyFile;
    FServer.RootCertificateFile := FRootCertificateFile;
    FServer.UseSSL              := True;
  end;
  FServer.PathName                := C_PATH_NAME;
  FServer.OnAllow                 := ServerAllow;
  FServer.OnHandshakeResponseSent := ServerHandshakeSent;
  FServer.OnDisconnect            := ServerDisconnect;
  FServer.OnMessageReceived       := ServerMessage;
  FServer.Active                  := True;
end;

destructor TRealtimeHub.Destroy;
begin
  if FServer <> nil then
  begin
    try
      FServer.Active := False;
    except
      on E: Exception do
        TApiLog.Error('Realtime: error while stopping: ' + E.ClassName + ': ' + E.Message);
    end;
  end;
  FServer.Free;
  FTickets.Free;
  FConnections.Free;
  FLock.Free;
  inherited;
end;

class procedure TRealtimeHub.Start(ASettings: TApiSettings);
begin
  if (FInstance <> nil) or (ASettings = nil) or (ASettings.RealtimePort <= 0) then
    Exit;
  FInstance := TRealtimeHub.Create(ASettings);
end;

class procedure TRealtimeHub.Stop;
begin
  FreeAndNil(FInstance);
end;

class function TRealtimeHub.IsRunning: Boolean;
begin
  Result := FInstance <> nil;
end;

class function TRealtimeHub.IsSecure: Boolean;
begin
  Result := (FInstance <> nil) and (FInstance.FCertificateFile <> '');
end;

class function TRealtimeHub.IssueTicket(AUsersID: Integer; ATokenExpiresAt: Int64): string;
begin
  if FInstance = nil then
    raise ERealtimeTicket.Create('Realtime server is not running');
  Result := FInstance.FTickets.Issue(AUsersID, ATokenExpiresAt, TApiJwt.UnixNow);
end;

class function TRealtimeHub.TicketLifetimeSeconds: Integer;
begin
  Result := C_TICKET_LIFETIME;
end;

class function TRealtimeHub.Port: Integer;
begin
  if FInstance <> nil then
    Result := FInstance.FPort
  else
    Result := 0;
end;

class function TRealtimeHub.PathName: string;
begin
  Result := '/' + C_PATH_NAME;
end;

// TLS işleyicisi: yalnızca TLS 1.2, istemci sertifikası istenmez. Sahibi FServer'dır.
procedure TRealtimeHub.ServerCreateIOHandler(Sender: TObject; var AIOHandler: TIdServerIOHandler);
var
  LHandler: TIdServerIOHandlerSSLOpenSSL;
begin
  LHandler := TIdServerIOHandlerSSLOpenSSL.Create(FServer);
  LHandler.SSLOptions.CertFile     := FCertificateFile;
  LHandler.SSLOptions.KeyFile      := FKeyFile;
  LHandler.SSLOptions.RootCertFile := FRootCertificateFile;
  LHandler.SSLOptions.Mode         := sslmServer;
  LHandler.SSLOptions.VerifyMode   := [];
  LHandler.SSLOptions.VerifyDepth  := 0;
  LHandler.SSLOptions.SSLVersions  := [sslvTLSv1_2];
  AIOHandler := LHandler;
end;

class procedure TRealtimeHub.NotifyUsers(const AUsers: TArray<Integer>; const AJson: string);
begin
  if (FInstance = nil) or (Length(AUsers) = 0) then
    Exit;
  try
    FInstance.SendTo(AUsers, AJson);
  except
    on E: Exception do
      TApiLog.Warn('Realtime: event could not be sent: ' + E.ClassName + ': ' + E.Message);
  end;
end;

// El sıkışma isteğindeki "X-HV-Token: <token>" değerini döndürür (yoksa boş). Kütüphane başlık listesini
// NameValueSeparator = ':' ile tutar (TTMSFNCWebSocketRequest.Create), bu yüzden Values ile okunur.
function TRealtimeHub.ReadToken(AConnection: TTMSFNCWebSocketConnection): string;
begin
  Result := '';
  if (AConnection.HandshakeRequest = nil) or (AConnection.HandshakeRequest.RawHeaders = nil) then
    Exit;
  Result := Trim(AConnection.HandshakeRequest.RawHeaders.Values[C_HEADER_TOKEN]);
end;

// El sıkışma adresindeki "?ticket=<bilet>" değerini döndürür (yoksa boş).
function TRealtimeHub.ReadTicket(AConnection: TTMSFNCWebSocketConnection): string;
begin
  Result := '';
  if AConnection.HandshakeRequest = nil then
    Exit;
  Result := TRealtimeTicketStore.TicketFromQuery(AConnection.HandshakeRequest.QueryParams);
end;

// El sıkışma: başlıktaki token ya da adresteki bilet geçerli değilse bağlantı reddedilir (kütüphane 400
// döndürür). Başlık varsa bilete bakılmaz.
procedure TRealtimeHub.ServerAllow(Sender: TObject; AConnection: TTMSFNCWebSocketServerConnection;
  var AAllow: Boolean);
var
  LExpiresAt: Int64;
  LOrigin: string;
  LSession: TRealtimeSession;
  LToken: string;
  LUsersID: Integer;
begin
  if not AAllow then
  begin
    // Kütüphanenin kendi denetimi (başlıklar, sürüm, yol) geçmedi; nedeni görülsün diye istenen yol loglanır.
    if AConnection.HandshakeRequest <> nil then
      TApiLog.Warn('Realtime: handshake refused by the library. Peer=' + AConnection.PeerIP + ' Resource=' +
        AConnection.HandshakeRequest.Resource)
    else
      TApiLog.Warn('Realtime: handshake refused by the library. Peer=' + AConnection.PeerIP);
    Exit;
  end;
  LToken := ReadToken(AConnection);
  if LToken <> '' then
    AAllow := TApiJwt.TryReadToken(LToken, TApiRuntime.JwtSecret, LUsersID, LExpiresAt)
  else
  begin
    LOrigin := '';
    if AConnection.HandshakeRequest <> nil then
      LOrigin := AConnection.HandshakeRequest.Origin;
    if (LOrigin <> '') and not TApiCorsMiddleware.OriginAllowed(LOrigin, FOrigins) then
    begin
      TApiLog.Warn('Realtime: connection rejected (origin not allowed). Peer=' + AConnection.PeerIP +
        ' Origin=' + Copy(LOrigin, 1, 200));
      AAllow := False;
      Exit;
    end;
    AAllow := FTickets.Redeem(ReadTicket(AConnection), TApiJwt.UnixNow, LUsersID, LExpiresAt);
  end;
  if AAllow then
  begin
    LSession           := TRealtimeSession.Create;
    LSession.UsersID   := LUsersID;
    LSession.ExpiresAt := LExpiresAt;
    AConnection.UserData     := LSession;
    AConnection.OwnsUserData := True;
  end
  else
    TApiLog.Warn('Realtime: connection rejected (invalid token or ticket). Peer=' + AConnection.PeerIP);
end;

// El sıkışma tamamlandı: bağlantı olay almaya hazır.
procedure TRealtimeHub.ServerHandshakeSent(Sender: TObject; AConnection: TTMSFNCWebSocketServerConnection);
begin
  if not (AConnection.UserData is TRealtimeSession) then
    Exit;
  FLock.Enter;
  try
    if not FConnections.Contains(AConnection) then
      FConnections.Add(AConnection);
  finally
    FLock.Leave;
  end;
  TApiLog.Info(Format('Realtime: connected. UsersID=%d', [TRealtimeSession(AConnection.UserData).UsersID]));
end;

// Kütüphane bağlantıyı bu olaydan sonra serbest bırakır; listeden çıkarma kilit altındadır.
procedure TRealtimeHub.ServerDisconnect(Sender: TObject; AConnection: TTMSFNCWebSocketConnection);
begin
  FLock.Enter;
  try
    if AConnection is TTMSFNCWebSocketServerConnection then
      FConnections.Remove(TTMSFNCWebSocketServerConnection(AConnection));
  finally
    FLock.Leave;
  end;
end;

// İstemciden beklenen tek mesaj token yenilemedir: {"type":"auth","token":"..."}. Token aynı kullanıcıya
// aitse bağlantının süresi uzar; değilse mesaj yok sayılır. Diğer mesajlar yok sayılır.
procedure TRealtimeHub.ServerMessage(Sender: TObject; AConnection: TTMSFNCWebSocketConnection;
  const AMessage: string);
var
  LExpiresAt: Int64;
  LJson: TJSONValue;
  LSession: TRealtimeSession;
  LToken: string;
  LUsersID: Integer;
begin
  if (Length(AMessage) > C_MAX_CLIENT_MESSAGE) or not (AConnection is TTMSFNCWebSocketServerConnection) or
    not (TTMSFNCWebSocketServerConnection(AConnection).UserData is TRealtimeSession) then
    Exit;
  LToken := '';
  LJson  := TJSONObject.ParseJSONValue(AMessage);
  try
    if (LJson is TJSONObject) and (TJSONObject(LJson).GetValue<string>(C_FIELD_TYPE, '') = C_TYPE_AUTH) then
      LToken := TJSONObject(LJson).GetValue<string>(C_FIELD_TOKEN, '');
  finally
    LJson.Free;
  end;
  if (LToken <> '') and TApiJwt.TryReadToken(LToken, TApiRuntime.JwtSecret, LUsersID, LExpiresAt) then
  begin
    LSession := TRealtimeSession(TTMSFNCWebSocketServerConnection(AConnection).UserData);
    FLock.Enter;
    try
      if LSession.UsersID = LUsersID then
      begin
        LSession.ExpiresAt := LExpiresAt;
        TApiLog.Debug(Format('Realtime: token renewed. UsersID=%d', [LUsersID]));
      end;
    finally
      FLock.Leave;
    end;
  end;
end;

// Olayı alıcıların açık bağlantılarına yazar. Süresi dolmuş bağlantıya olay gitmez; bağlantı kapatılır
// (istemci yeni token ile yeniden bağlanır). Bir bağlantıdaki hata diğerlerini etkilemez.
procedure TRealtimeHub.SendTo(const AUsers: TArray<Integer>; const AJson: string);
var
  LConnection: TTMSFNCWebSocketServerConnection;
  LCount: Integer;
  LExpired: Integer;
  LFailed: Integer;
  LIndex: Integer;
  LNow: Int64;
  LSent: Integer;
  LSession: TRealtimeSession;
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
    FLock.Enter;
    try
      LCount := FConnections.Count;
      for LIndex := 0 to FConnections.Count - 1 do
      begin
        LConnection := FConnections[LIndex];
        LSession    := TRealtimeSession(LConnection.UserData);
        if LTargets.ContainsKey(LSession.UsersID) then
        begin
          try
            if LSession.ExpiresAt > LNow then
            begin
              LConnection.Send(AJson);
              Inc(LSent);
            end
            else
            begin
              Inc(LExpired);
              LConnection.SendClose('');
            end;
          except
            on E: Exception do
            begin
              Inc(LFailed);
              TApiLog.Warn(Format('Realtime: send failed. UsersID=%d %s: %s',
                [LSession.UsersID, E.ClassName, E.Message]));
            end;
          end;
        end;
      end;
    finally
      FLock.Leave;
    end;
  finally
    LTargets.Free;
  end;
  // Teşhis (logLevel = DEBUG): kaç bağlantıya gönderildi; süresi dolduğu için kapatılan ya da hata veren var mı.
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

class procedure TRealtimeEvents.ChannelChanged(AConnection: TFDConnection; AChannelID: Integer);
var
  LJson: TJSONObject;
begin
  if not TRealtimeHub.IsRunning or (AChannelID <= 0) then
    Exit;
  try
    LJson := TJSONObject.Create;
    try
      LJson.AddPair(C_FIELD_TYPE, C_TYPE_CHANNEL);
      LJson.AddPair(C_FIELD_CHANNEL_ID, TJSONNumber.Create(AChannelID));
      TRealtimeHub.NotifyUsers(ChannelAudience(AConnection, AChannelID), LJson.ToJSON);
    finally
      LJson.Free;
    end;
  except
    on E: Exception do
      TApiLog.Warn('Realtime: channel event failed: ' + E.ClassName + ': ' + E.Message);
  end;
end;

end.
