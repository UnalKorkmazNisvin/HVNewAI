unit uRealtimeHub;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  VCL.TMSFNCWebSocketCommon,
  VCL.TMSFNCWebSocketServer;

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
  /// Kimlik: istemci el sıkışmada "X-HV-Token: <access token>" başlığını gönderir. Authorization başlığı
  /// kullanılmaz: kütüphanenin altındaki Indy HTTP sunucusu Basic dışındaki şemaları (Bearer) isteği bizim koda
  /// iletmeden reddeder. Token
  /// TApiJwt.TryReadToken ile doğrulanır, geçersizse bağlantı reddedilir. Token ve olay içeriği loglanmaz.
  ///
  /// Thread'ler: kütüphanenin olayları bağlantının kendi thread'inde çalışır (AutoSyncEvents kapalı: serviste
  /// ana thread mesaj döngüsü yoktur); NotifyUsers REST istek thread'lerinden çağrılır. Bağlantı listesine her
  /// erişim FLock ile korunur. Kütüphane bağlantıyı OnDisconnect'ten SONRA serbest bıraktığı için, listeden
  /// çıkarma kilit altında yapıldığında gönderim sırasında bağlantı yok olmaz.
  TRealtimeHub = class
  strict private
    class var FInstance: TRealtimeHub;
    FConnections: TList<TTMSFNCWebSocketServerConnection>;
    FLock: TCriticalSection;
    FServer: TTMSFNCWebSocketServer;
    function ReadToken(AConnection: TTMSFNCWebSocketConnection): string;
    procedure SendTo(const AUsers: TArray<Integer>; const AJson: string);
    procedure ServerAllow(Sender: TObject; AConnection: TTMSFNCWebSocketServerConnection; var AAllow: Boolean);
    procedure ServerDisconnect(Sender: TObject; AConnection: TTMSFNCWebSocketConnection);
    procedure ServerHandshakeSent(Sender: TObject; AConnection: TTMSFNCWebSocketServerConnection);
    procedure ServerMessage(Sender: TObject; AConnection: TTMSFNCWebSocketConnection; const AMessage: string);
  public
    constructor Create(APort: Integer);
    destructor Destroy; override;
    /// Sunucuyu başlatır (APort <= 0 ise başlatmaz). Port dinlenemezse exception fırlatır.
    class procedure Start(APort: Integer); static;
    class procedure Stop; static;
    class function IsRunning: Boolean; static;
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

{ TRealtimeHub }

constructor TRealtimeHub.Create(APort: Integer);
begin
  inherited Create;
  FLock        := TCriticalSection.Create;
  FConnections := TList<TTMSFNCWebSocketServerConnection>.Create;
  FServer      := TTMSFNCWebSocketServer.Create(nil);
  FServer.AutoSyncEvents          := False;
  FServer.Port                    := APort;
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
  FConnections.Free;
  FLock.Free;
  inherited;
end;

class procedure TRealtimeHub.Start(APort: Integer);
begin
  if (FInstance <> nil) or (APort <= 0) then
    Exit;
  FInstance := TRealtimeHub.Create(APort);
end;

class procedure TRealtimeHub.Stop;
begin
  FreeAndNil(FInstance);
end;

class function TRealtimeHub.IsRunning: Boolean;
begin
  Result := FInstance <> nil;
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

// El sıkışma: token geçerli değilse bağlantı reddedilir (kütüphane 400 döndürür).
procedure TRealtimeHub.ServerAllow(Sender: TObject; AConnection: TTMSFNCWebSocketServerConnection;
  var AAllow: Boolean);
var
  LExpiresAt: Int64;
  LSession: TRealtimeSession;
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
  AAllow := TApiJwt.TryReadToken(ReadToken(AConnection), TApiRuntime.JwtSecret, LUsersID, LExpiresAt);
  if AAllow then
  begin
    LSession           := TRealtimeSession.Create;
    LSession.UsersID   := LUsersID;
    LSession.ExpiresAt := LExpiresAt;
    AConnection.UserData     := LSession;
    AConnection.OwnsUserData := True;
  end
  else
    TApiLog.Warn('Realtime: connection rejected (invalid token). Peer=' + AConnection.PeerIP);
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
