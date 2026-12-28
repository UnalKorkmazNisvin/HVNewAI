unit uPortalPasswordMails;

interface

uses
  System.Classes,
  System.Generics.Collections,
  System.SyncObjs,
  uPortalAccountRepository;

type
  TPortalMailRequest = record
    Email: string;
    Language: string;
    IpAddress: string;
  end;

  /// Portalın parola bağlantılarını gönderir ("ilk giriş" ve "parolamı unuttum"). İstek sıraya alınır, adresin kayıtlı
  /// olup olmadığına burada bakılır: ekran her adreste aynı cevabı aynı sürede verir. Sıra bellektedir; servis durursa
  /// bekleyenler gitmez, kullanıcı yeniden ister. Bağlantının kendisi hiçbir yere yazılmaz ve loglanmaz.
  /// 'PortalPasswordMail' 0 iken ya da mail anahtarı / portalUrl yokken hiçbir mail çıkmaz.
  TPortalPasswordMails = class(TThread)
  strict private
    class var FInstance: TPortalPasswordMails;
    var
      FQueue: TQueue<TPortalMailRequest>;
      FWakeUp: TEvent;
    procedure Add(const ARequest: TPortalMailRequest);
    function TryTake(out ARequest: TPortalMailRequest): Boolean;
    procedure Process(const ARequest: TPortalMailRequest);
    /// Gönderimden hemen önce: servis duruyorsa ya da mail bu arada kapatıldıysa gönderilmez.
    function CanDeliver(AAccounts: TPortalAccountRepository): Boolean;
    procedure Deliver(AAccounts: TPortalAccountRepository; const ARequest: TPortalMailRequest);
  protected
    procedure Execute; override;
    procedure TerminatedSet; override;
  public const
    C_LINK_MINUTES = 60;
  public
    constructor Create;
    destructor Destroy; override;
    class procedure Launch; static;
    class procedure Shutdown; static;
    /// Ayarlar mail göndermeye yetiyor mu (anahtar, gönderen, portalUrl ve mailin gideceği yer)
    class function IsConfigured: Boolean; static;
    class procedure Enqueue(const AEmail: string; const ALanguage: string; const AIpAddress: string); static;
  end;

implementation

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  uApiCrypto,
  uApiDatabase,
  uApiLog,
  uApiRuntime,
  uBookingMailer,
  uPortalMail;

const
  C_MAX_QUEUE   = 500;
  C_TOKEN_BYTES = 32;
  C_IDLE_MS     = 60 * 1000;

constructor TPortalPasswordMails.Create;
begin
  inherited Create(True);
  FreeOnTerminate := False;
  // Kendiliğinden sıfırlanan olay: yeni istek ya da durdurma
  FWakeUp := TEvent.Create(nil, False, False, '');
  FQueue  := TQueue<TPortalMailRequest>.Create;
end;

destructor TPortalPasswordMails.Destroy;
begin
  // inherited Terminate + WaitFor yapar; alanlar ondan sonra serbest kalır.
  inherited;
  FQueue.Free;
  FWakeUp.Free;
end;

class procedure TPortalPasswordMails.Launch;
begin
  if FInstance <> nil then
    Exit;
  FInstance := TPortalPasswordMails.Create;
  FInstance.Start;
end;

/// Sunucu durduktan sonra çağrılır: istek thread'leri FInstance'ı okur.
class procedure TPortalPasswordMails.Shutdown;
begin
  FreeAndNil(FInstance);
end;

class function TPortalPasswordMails.IsConfigured: Boolean;
begin
  Result := (Trim(TApiRuntime.Settings.MailApiKey) <> '') and (Trim(TApiRuntime.Settings.MailSender) <> '')
    and (Trim(TApiRuntime.Settings.PortalUrl) <> '') and TApiRuntime.Settings.HasMailTarget;
end;

class procedure TPortalPasswordMails.Enqueue(const AEmail: string; const ALanguage: string; const AIpAddress: string);
var
  LRequest: TPortalMailRequest;
begin
  LRequest.Email     := AEmail;
  LRequest.Language  := ALanguage;
  LRequest.IpAddress := AIpAddress;
  if FInstance <> nil then
    FInstance.Add(LRequest);
end;

procedure TPortalPasswordMails.TerminatedSet;
begin
  inherited;
  FWakeUp.SetEvent;
end;

procedure TPortalPasswordMails.Add(const ARequest: TPortalMailRequest);
var
  LIsFull: Boolean;
begin
  TMonitor.Enter(FQueue);
  try
    LIsFull := FQueue.Count >= C_MAX_QUEUE;
    if not LIsFull then
      FQueue.Enqueue(ARequest);
  finally
    TMonitor.Exit(FQueue);
  end;
  if LIsFull then
    TApiLog.Warn('Portal password links: the queue is full; a request was dropped. IP=' + ARequest.IpAddress)
  else
    FWakeUp.SetEvent;
end;

function TPortalPasswordMails.TryTake(out ARequest: TPortalMailRequest): Boolean;
begin
  ARequest := Default(TPortalMailRequest);
  TMonitor.Enter(FQueue);
  try
    Result := FQueue.Count > 0;
    if Result then
      ARequest := FQueue.Dequeue;
  finally
    TMonitor.Exit(FQueue);
  end;
end;

procedure TPortalPasswordMails.Execute;
var
  LRequest: TPortalMailRequest;
begin
  NameThreadForDebugging('PortalPasswordMails');
  while not Terminated do
  begin
    if TryTake(LRequest) then
      Process(LRequest)
    else
      FWakeUp.WaitFor(C_IDLE_MS);
  end;
end;

/// Hata loglanır ve istek düşer; kullanıcı yeniden ister.
procedure TPortalPasswordMails.Process(const ARequest: TPortalMailRequest);
var
  LAccounts: TPortalAccountRepository;
  LConnection: TFDConnection;
begin
  try
    LConnection := TApiDatabase.NewJobConnection;
    try
      LAccounts := TPortalAccountRepository.Create(LConnection);
      try
        Deliver(LAccounts, ARequest);
      finally
        LAccounts.Free;
      end;
    finally
      LConnection.Free;
    end;
  except
    on E: Exception do
      TApiLog.Error('Portal password links: a request failed: ' + E.ClassName + ': ' + E.Message);
  end;
end;

function TPortalPasswordMails.CanDeliver(AAccounts: TPortalAccountRepository): Boolean;
begin
  Result := not Terminated and AAccounts.IsMailOpen;
end;

procedure TPortalPasswordMails.Deliver(AAccounts: TPortalAccountRepository; const ARequest: TPortalMailRequest);
var
  LBody: string;
  LKey: string;
  LLinkID: Integer;
  LMailTo: string;
  LOutcome: TMailOutcome;
  LToken: string;
begin
  LToken := TApiCrypto.Base64UrlEncode(TApiCrypto.RandomBytes(C_TOKEN_BYTES));
  if not IsConfigured or not AAccounts.AddLink(ARequest.Email, TApiCrypto.Sha256Hex(LToken), ARequest.IpAddress,
    C_LINK_MINUTES, LLinkID, LMailTo) then
  begin
    TApiLog.Info('Portal password links: no mail for this request (address, limit or setting). IP='
      + ARequest.IpAddress);
    Exit;
  end;
  LKey     := TApiRuntime.Settings.MailApiKey;
  LBody    := TPortalMail.RequestBody(LKey, TApiRuntime.Settings.MailFrom, LMailTo,
    TPortalMail.LinkOf(TApiRuntime.Settings.PortalUrl, LToken), TApiRuntime.Settings.CompanyName, ARequest.Language,
    C_LINK_MINUTES);
  LOutcome := TBookingMailer.SendBody(LBody, LKey, TApiRuntime.Settings.MailTestAddress, TBookingMailer.Probe,
    function: Boolean
    begin
      Result := CanDeliver(AAccounts);
    end,
    TBookingMailer.Post);
  AAccounts.FinishLink(LLinkID, LOutcome.Status, LOutcome.ProviderID, LOutcome.ErrorText);
  // Hata metni alıcının adresini içerebilir; log'a değil [auth].[PortalPasswordLinks]'e yazılır.
  if LOutcome.Status = C_MAIL_SENT then
    TApiLog.Info(Format('Portal password links: link %d was sent.', [LLinkID]))
  else
    TApiLog.Warn(Format('Portal password links: link %d was not confirmed as sent (status %d).',
      [LLinkID, LOutcome.Status]));
end;

end.
