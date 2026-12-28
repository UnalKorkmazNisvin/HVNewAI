unit uBookingJobs;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.SyncObjs,
  FireDAC.Comp.Client,
  uBookingMailer,
  uBookingSchedule;

type
  /// Rezervasyonun zamanlanmış görevleri (Sql\130, Sql\135). Servisle birlikte başlar ve durur; tek thread'dir.
  ///   - ExpireOptions, 2 dakikada bir: süresi dolan opsiyonları bırakır.
  ///   - FillBookingRates, 30 dakikada bir: kuru sonradan gelen tutarları doldurur.
  ///   - CompareAllotments, gecede bir (03:00-06:00): kontenjanın Sold sayısını rezervasyonlarla otel otel
  ///     karşılaştırır ve farkları loglar; düzeltmez (@Apply = 0). Oteller arasında öteki görevlerin zamanı
  ///     gelirse önce onlar çalışır.
  ///   - TakeConfirmationMail, dakikada bir: otele bekleyen teyit isteklerini bildirir, her turda tek mail. Mail
  ///     yalnızca 'BookingConfirmationMail' 1 ve ayarlarda mail anahtarı varken çıkar; ikisi de kurulumda kapalıdır.
  /// Rezervasyon girişi kapalıyken ('BookingEntryOpen' = 0) dördü de boş döner: eski sistemden aktarımla çakışmazlar.
  /// Her farklı hata bir kez loglanır; görev yeniden çalışınca bir satır yazılır.
  TBookingJobs = class(TThread)
  strict private
    class var FInstance: TBookingJobs;
    var
      FAuditDay: TDate;
      FAuditDiffs: Integer;
      FAuditFailed: Integer;
      FAuditFailures: Integer;
      FAuditHotels: TQueue<Integer>;
      FAuditSkipped: Integer;
      FConnection: TFDConnection;
      FExpireAt: UInt64;
      FExpireSkipped: Integer;
      FLock: TObject;
      FMailAt: UInt64;
      FMailDowns: Integer;
      FRatesAt: UInt64;
      FSchedule: TBookingSchedule;
      FStopEvent: TEvent;
    /// İşi kendi bağlantısıyla çalıştırır. Hata loglanır, dışarı çıkmaz; False döner.
    function RunJob(const AName: string; const AWork: TProc<TFDConnection>): Boolean;
    procedure SetConnection(AConnection: TFDConnection);
    procedure ExpireOptions;
    procedure FillRates;
    procedure SendNextMail;
    function TakeMail(AConnection: TFDConnection; out AMail: TBookingMail): Boolean;
    function DeliverMail(AConnection: TFDConnection; const AMail: TBookingMail): TMailOutcome;
    /// Gönderimden hemen önce: servis duruyorsa, mail bu arada kapatıldıysa ya da veritabanı okunamıyorsa gönderilmez;
    /// istekler sıraya döner.
    function CanDeliver(AConnection: TFDConnection; const AMail: TBookingMail): Boolean;
    /// Sonuç yazılamazsa mail "bilinmiyor" kalırdı: birkaç kez, her seferinde yeni bağlantıyla denenir.
    procedure FinishMail(AConnection: TFDConnection; const AMail: TBookingMail; const AOutcome: TMailOutcome);
    procedure WriteOutcome(AConnection: TFDConnection; const AMail: TBookingMail; const AOutcome: TMailOutcome);
    /// Sıradaki tura kadar bekleme; sırada mail varsa kısadır.
    function WaitTime: Cardinal;
    procedure StartAudit;
    procedure AuditNextHotel;
    procedure FinishAudit;
    procedure LogDifferences(AProc: TFDStoredProc);
  protected
    procedure Execute; override;
    procedure TerminatedSet; override;
  public
    constructor Create;
    destructor Destroy; override;
    /// Döngüyü başlatır (zaten çalışıyorsa bir şey yapmaz).
    class procedure Launch; static;
    /// Döngüyü durdurur; sürmekte olan komut iptal edilir ve bitmesi beklenir.
    class procedure Shutdown; static;
  end;

implementation

uses
  FireDAC.Stan.Error,
  FireDAC.Stan.Param,
  uApiDatabase,
  uApiLog,
  uApiRuntime,
  uApiStoredProc;

const
  C_TICK_MS       = 15 * 1000;
  C_EXPIRE_MS     = 2 * 60 * 1000;
  C_RATES_MS      = 30 * 60 * 1000;
  C_MAIL_MS       = 60 * 1000;
  // Sırada başka mail olabilir
  C_MAIL_NEXT_MS  = 500;
  // Sağlayıcıya ulaşılamıyorsa ara her seferinde uzar: 5, 10, ... 30 dakika.
  C_MAIL_DOWN_MS  = 5 * 60 * 1000;
  C_MAX_DOWNS     = 6;
  // Mailin sonucu yazılamazsa denemeler arasında beklenen süre: 2, 4 saniye
  C_WRITE_WAIT_MS = 2000;
  // Denetimin farkları tabloda tutulmaz; ilk C_MAX_LOGGED fark log'a yazılır.
  C_MAX_LOGGED    = 20;
  C_MAX_FAILURES  = 3;
  C_SQL_CONFLICT  = 50409;
  C_SCHEMA        = 'booking';
  C_PROC_EXPIRE   = 'ExpireOptions';
  C_PROC_RATES    = 'FillBookingRates';
  C_PROC_HOTELS   = 'GetAuditHotels';
  C_PROC_COMPARE  = 'CompareAllotments';
  C_PROC_MAIL     = 'TakeConfirmationMail';
  C_PROC_MAIL_ASK = 'CheckConfirmationMail';
  C_PROC_MAIL_END = 'FinishConfirmationMail';

{ TBookingJobs }

constructor TBookingJobs.Create;
begin
  inherited Create(True);
  FreeOnTerminate := False;
  // Elle sıfırlanan olay: yalnızca durdurma için kurulur.
  FStopEvent   := TEvent.Create(nil, True, False, '');
  FLock        := TObject.Create;
  FAuditHotels := TQueue<Integer>.Create;
  FSchedule    := TBookingSchedule.Create;
end;

destructor TBookingJobs.Destroy;
begin
  // inherited Terminate + WaitFor yapar (TerminatedSet olayı kurar); alanlar ondan sonra serbest kalır.
  inherited;
  FSchedule.Free;
  FAuditHotels.Free;
  FLock.Free;
  FStopEvent.Free;
end;

class procedure TBookingJobs.Launch;
begin
  if FInstance <> nil then
    Exit;
  FInstance := TBookingJobs.Create;
  FInstance.Start;
end;

class procedure TBookingJobs.Shutdown;
begin
  FreeAndNil(FInstance);
end;

/// Durduran thread'de çalışır. Uzun süren komut (kalabalık otelin denetimi) sunucuda iptal edilir; yordamlar XACT_ABORT
/// ile yazıldığı için yarım iş geri alınır.
procedure TBookingJobs.TerminatedSet;
begin
  inherited;
  FStopEvent.SetEvent;
  TMonitor.Enter(FLock);
  try
    if FConnection <> nil then
    begin
      try
        FConnection.AbortJob(False);
      except
        // İptal edilemezse komutun bitmesi beklenir; servisin durması engellenmez.
        on E: Exception do
          TApiLog.Warn('Booking jobs: the running command could not be cancelled: ' + E.Message);
      end;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TBookingJobs.SetConnection(AConnection: TFDConnection);
begin
  TMonitor.Enter(FLock);
  try
    FConnection := AConnection;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TBookingJobs.Execute;
begin
  NameThreadForDebugging('BookingJobs');
  while not Terminated do
  begin
    if GetTickCount64 >= FExpireAt then
      ExpireOptions;
    if not Terminated and (GetTickCount64 >= FRatesAt) then
      FillRates;
    if not Terminated and (GetTickCount64 >= FMailAt) then
      SendNextMail;
    if not Terminated then
    begin
      if FAuditHotels.Count > 0 then
        AuditNextHotel
      else if TBookingSchedule.IsAuditDue(Now, FAuditDay) then
        StartAudit
      else
        FStopEvent.WaitFor(WaitTime);
    end;
  end;
end;

function TBookingJobs.WaitTime: Cardinal;
var
  LNow: UInt64;
begin
  Result := C_TICK_MS;
  LNow   := GetTickCount64;
  if FMailAt <= LNow then
    Result := 0
  else if FMailAt - LNow < Result then
    Result := Cardinal(FMailAt - LNow);
end;

function TBookingJobs.RunJob(const AName: string; const AWork: TProc<TFDConnection>): Boolean;
var
  LConnection: TFDConnection;
  LText: string;
begin
  Result := False;
  try
    // Bağlantı havuzdan değildir: hata sonrası kapanır, yordamın oturum kilitleri ve transaction'ı onunla biter.
    LConnection := TApiDatabase.NewJobConnection;
    try
      SetConnection(LConnection);
      try
        if not Terminated then
          AWork(LConnection);
      finally
        SetConnection(nil);
      end;
    finally
      LConnection.Free;
    end;
    Result := True;
    if not Terminated and FSchedule.IsRecovered(AName) then
      TApiLog.Info(Format('Booking jobs: %s works again.', [AName]));
  except
    on E: Exception do
    begin
      LText := E.ClassName + ': ' + E.Message;
      if not Terminated and FSchedule.IsNewError(AName, LText) then
        TApiLog.Error(Format('Booking jobs: %s failed and will be tried again: %s', [AName, LText]));
    end;
  end;
end;

procedure TBookingJobs.ExpireOptions;
begin
  RunJob(C_PROC_EXPIRE,
    procedure(AConnection: TFDConnection)
    var
      LExpired: Integer;
      LProc: TFDStoredProc;
      LSkipped: Integer;
    begin
      LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_EXPIRE);
      try
        LProc.Open;
        LExpired := LProc.FieldByName('Expired').AsInteger;
        LSkipped := LProc.FieldByName('Skipped').AsInteger;
        // Hep aynı kayıtlar kalıyorsa her 2 dakikada bir satır yazılmaz.
        if (LExpired > 0) or (LSkipped <> FExpireSkipped) then
          TApiLog.Info(Format('Booking jobs: %d expired option(s) released, %d left for the next run.',
            [LExpired, LSkipped]));
        FExpireSkipped := LSkipped;
      finally
        LProc.Free;
      end;
    end);
  FExpireAt := GetTickCount64 + C_EXPIRE_MS;
end;

procedure TBookingJobs.FillRates;
begin
  RunJob(C_PROC_RATES,
    procedure(AConnection: TFDConnection)
    var
      LProc: TFDStoredProc;
    begin
      LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_RATES);
      try
        TApiStoredProc.Param(LProc, 'IsJob').Value := 1;
        LProc.Open;
        // Missing: bülteni ya da etkin dövizi olmadığı için bekleyen tutarlar.
        if LProc.FieldByName('Filled').AsInteger > 0 then
          TApiLog.Info(Format('Booking jobs: exchange rate written to %d amount(s), %d still without a rate.',
            [LProc.FieldByName('Filled').AsInteger, LProc.FieldByName('Missing').AsInteger]));
      finally
        LProc.Free;
      end;
    end);
  FRatesAt := GetTickCount64 + C_RATES_MS;
end;

/// Bir turda bir mail gider; arada öteki görevlerin zamanı gelmişse önce onlar çalışır.
procedure TBookingJobs.SendNextMail;
var
  LWait: UInt64;
begin
  LWait := C_MAIL_MS;
  RunJob(C_PROC_MAIL,
    procedure(AConnection: TFDConnection)
    var
      LMail: TBookingMail;
      LOutcome: TMailOutcome;
    begin
      if TakeMail(AConnection, LMail) then
      begin
        LOutcome := DeliverMail(AConnection, LMail);
        FinishMail(AConnection, LMail, LOutcome);
        if LOutcome.IsServiceDown then
        begin
          if FMailDowns < C_MAX_DOWNS then
            Inc(FMailDowns);
          LWait := UInt64(C_MAIL_DOWN_MS) * UInt64(FMailDowns);
        end
        else if LOutcome.Status <> C_MAIL_NOT_TRIED then
        begin
          FMailDowns := 0;
          LWait      := C_MAIL_NEXT_MS;
        end;
      end;
    end);
  FMailAt := GetTickCount64 + LWait;
end;

function TBookingJobs.TakeMail(AConnection: TFDConnection; out AMail: TBookingMail): Boolean;
var
  LProc: TFDStoredProc;
begin
  AMail := Default(TBookingMail);
  LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_MAIL);
  try
    // Anahtar, gönderen ya da şablon yoksa yordam mail almaz; bekleyen varsa 422 verir ve bir kez loglanır.
    TApiStoredProc.Param(LProc, 'CanSend').Value := Ord(TApiRuntime.Settings.HasBookingMail);
    LProc.Open;
    Result := not LProc.Eof;
    if Result then
    begin
      AMail.MailID     := LProc.FieldByName('MailID').AsInteger;
      AMail.HotelID    := LProc.FieldByName('HotelID').AsInteger;
      AMail.MailType   := LProc.FieldByName('MailType').AsInteger;
      AMail.Requests   := LProc.FieldByName('Requests').AsInteger;
      AMail.HotelName  := LProc.FieldByName('HotelName').AsString;
      AMail.Recipients := LProc.FieldByName('Recipients').AsString;
      if AMail.MailType = C_MAIL_CANCELLED then
        AMail.TemplateID := TApiRuntime.Settings.MailTemplateCancelled
      else
        AMail.TemplateID := TApiRuntime.Settings.MailTemplateNew;
      AMail.CompanyName := TApiRuntime.Settings.CompanyName;
      AMail.PortalUrl   := TApiRuntime.Settings.PortalUrl;
    end;
  finally
    LProc.Free;
  end;
end;

function TBookingJobs.DeliverMail(AConnection: TFDConnection; const AMail: TBookingMail): TMailOutcome;
begin
  Result := TBookingMailer.Send(AMail, TApiRuntime.Settings.MailApiKey, TApiRuntime.Settings.MailFrom,
    TApiRuntime.Settings.MailTestAddress, TBookingMailer.Probe,
    function: Boolean
    begin
      Result := CanDeliver(AConnection, AMail);
    end,
    TBookingMailer.Post);
end;

function TBookingJobs.CanDeliver(AConnection: TFDConnection; const AMail: TBookingMail): Boolean;
var
  LProc: TFDStoredProc;
begin
  Result := False;
  if Terminated then
    Exit;
  try
    LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_MAIL_ASK);
    try
      TApiStoredProc.Param(LProc, 'MailID').Value := AMail.MailID;
      LProc.Open;
      Result := LProc.FieldByName('CanSend').AsInteger = 1;
    finally
      LProc.Free;
    end;
    if FSchedule.IsRecovered(C_PROC_MAIL_ASK) then
      TApiLog.Info(Format('Booking jobs: %s works again.', [C_PROC_MAIL_ASK]));
  except
    // Dışarı çıksaydı hiç gönderilmemiş mail "bilinmiyor" olurdu.
    on E: Exception do
    begin
      if not Terminated and FSchedule.IsNewError(C_PROC_MAIL_ASK, E.Message) then
        TApiLog.Error(Format('Booking jobs: %s failed, the mail is not sent now: %s', [C_PROC_MAIL_ASK, E.Message]));
    end;
  end;
end;

/// Hata metni alıcı adresi içerebilir; log'a değil [booking].[ConfirmationMails]'e yazılır.
procedure TBookingJobs.WriteOutcome(AConnection: TFDConnection; const AMail: TBookingMail;
  const AOutcome: TMailOutcome);
var
  LProc: TFDStoredProc;
begin
  LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_MAIL_END);
  try
    TApiStoredProc.Param(LProc, 'MailID').Value     := AMail.MailID;
    TApiStoredProc.Param(LProc, 'Status').Value     := AOutcome.Status;
    TApiStoredProc.Param(LProc, 'Error').Value      := AOutcome.ErrorText;
    TApiStoredProc.Param(LProc, 'ProviderID').Value := AOutcome.ProviderID;
    LProc.ExecProc;
  finally
    LProc.Free;
  end;
end;

procedure TBookingJobs.FinishMail(AConnection: TFDConnection; const AMail: TBookingMail;
  const AOutcome: TMailOutcome);
begin
  TBookingMailer.WriteResult(
    procedure(ATry: Integer)
    var
      LConnection: TFDConnection;
    begin
      if ATry = 0 then
        WriteOutcome(AConnection, AMail, AOutcome)
      else
      begin
        // İlk bağlantı kopmuş ya da servis dururken iptal edilmiş olabilir. Komut süresi kısa olan bağlantı kullanılır.
        LConnection := TApiDatabase.NewConnection;
        try
          WriteOutcome(LConnection, AMail, AOutcome);
        finally
          LConnection.Free;
        end;
      end;
    end,
    procedure(ATry: Integer)
    begin
      // Servis duruyorsa beklenmez.
      FStopEvent.WaitFor(Cardinal(C_WRITE_WAIT_MS * (ATry + 1)));
    end,
    function(AError: Exception): Boolean
    begin
      // 409: mail kapanmış; önceki deneme yazmış, yalnızca cevabı gelmemiştir.
      Result := (AError is EFDDBEngineException) and (EFDDBEngineException(AError).ErrorCode = C_SQL_CONFLICT);
    end);
  case AOutcome.Status of
    C_MAIL_NOT_TRIED:
      TApiLog.Info(Format('Booking mail: mail %d to hotel %d was taken back before it was sent.',
        [AMail.MailID, AMail.HotelID]));
    C_MAIL_SENT:
      TApiLog.Info(Format('Booking mail: mail %d to hotel %d was sent, %d room(s).',
        [AMail.MailID, AMail.HotelID, AMail.Requests]));
    C_MAIL_FAILED:
      TApiLog.Warn(Format('Booking mail: mail %d to hotel %d was not sent and will be tried again.',
        [AMail.MailID, AMail.HotelID]));
  else
    TApiLog.Warn(Format('Booking mail: the result of mail %d to hotel %d is unknown; it is not sent again by itself.',
      [AMail.MailID, AMail.HotelID]));
  end;
end;

/// Liste okunamazsa o gece yeniden denenmez; hata loglanır.
procedure TBookingJobs.StartAudit;
begin
  FAuditDay      := Date;
  FAuditDiffs    := 0;
  FAuditFailed   := 0;
  FAuditFailures := 0;
  FAuditSkipped  := 0;
  RunJob(C_PROC_HOTELS,
    procedure(AConnection: TFDConnection)
    var
      LProc: TFDStoredProc;
    begin
      LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_HOTELS);
      try
        LProc.Open;
        while not LProc.Eof do
        begin
          FAuditHotels.Enqueue(LProc.FieldByName('HotelID').AsInteger);
          LProc.Next;
        end;
      finally
        LProc.Free;
      end;
    end);
end;

procedure TBookingJobs.AuditNextHotel;
var
  LHotelID: Integer;
  LIsDone: Boolean;
begin
  LHotelID := FAuditHotels.Dequeue;
  LIsDone  := RunJob(Format('%s hotel %d', [C_PROC_COMPARE, LHotelID]),
    procedure(AConnection: TFDConnection)
    var
      LProc: TFDStoredProc;
    begin
      LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_COMPARE);
      try
        TApiStoredProc.Param(LProc, 'HotelID').Value := LHotelID;
        TApiStoredProc.Param(LProc, 'From').Clear;
        TApiStoredProc.Param(LProc, 'Apply').Value := 0;
        // Otel o anda satıştaysa yordam sonuç kümesinden sonra 409 verir; küme sonuna kadar okunmalıdır.
        LProc.FetchOptions.AutoClose := False;
        try
          LProc.Open;
          LogDifferences(LProc);
          LProc.NextRecordSet;
        except
          on E: EFDDBEngineException do
          begin
            if E.ErrorCode <> C_SQL_CONFLICT then
              raise;
            Inc(FAuditSkipped);
          end;
        end;
      finally
        LProc.Free;
      end;
    end);
  if LIsDone then
    FAuditFailures := 0
  else
  begin
    Inc(FAuditFailed);
    Inc(FAuditFailures);
    // Art arda hata: sunucuya ulaşılamıyordur; geri kalan binlerce otel tek tek denenip loglanmaz.
    if FAuditFailures >= C_MAX_FAILURES then
    begin
      Inc(FAuditFailed, FAuditHotels.Count);
      FAuditHotels.Clear;
    end;
  end;
  if (FAuditHotels.Count = 0) and not Terminated then
    FinishAudit;
end;

/// Sold: kontenjan satırındaki sayı; Booked: rezervasyonlardan sayılan.
procedure TBookingJobs.LogDifferences(AProc: TFDStoredProc);
begin
  while not AProc.Eof do
  begin
    Inc(FAuditDiffs);
    if FAuditDiffs <= C_MAX_LOGGED then
      TApiLog.Warn(Format('Allotment check: hotel=%d operator=%d day=%s contract=%d room=%d sold=%d booked=%d',
        [AProc.FieldByName('HotelID').AsInteger, AProc.FieldByName('OperatorID').AsInteger,
        FormatDateTime('yyyy-mm-dd', AProc.FieldByName('StayDate').AsDateTime),
        AProc.FieldByName('ContractID').AsInteger, AProc.FieldByName('RoomID').AsInteger,
        AProc.FieldByName('Sold').AsInteger, AProc.FieldByName('Booked').AsInteger]));
    AProc.Next;
  end;
end;

procedure TBookingJobs.FinishAudit;
var
  LText: string;
begin
  LText := Format('Allotment check: finished. Differences=%d, not checked: busy hotels=%d, failed hotels=%d',
    [FAuditDiffs, FAuditSkipped, FAuditFailed]);
  if FAuditDiffs > 0 then
    TApiLog.Warn(LText + '. To correct them run [booking].[CompareAllotments] with @Apply = 1.')
  else if FAuditFailed > 0 then
    TApiLog.Warn(LText)
  else
    TApiLog.Info(LText);
end;

end.
