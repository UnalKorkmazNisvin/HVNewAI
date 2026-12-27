unit uBookingJobs;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.SyncObjs,
  FireDAC.Comp.Client,
  uBookingSchedule;

type
  /// Rezervasyonun zamanlanmış görevleri (Sql\130). Servisle birlikte başlar ve durur; tek thread'dir.
  ///   - ExpireOptions, 2 dakikada bir: süresi dolan opsiyonları bırakır.
  ///   - FillBookingRates, 30 dakikada bir: kuru sonradan gelen tutarları doldurur.
  ///   - CompareAllotments, gecede bir (03:00-06:00): kontenjanın Sold sayısını rezervasyonlarla otel otel
  ///     karşılaştırır ve farkları loglar; düzeltmez (@Apply = 0). Oteller arasında öteki iki görevin zamanı
  ///     gelirse önce onlar çalışır.
  /// Rezervasyon girişi kapalıyken ('BookingEntryOpen' = 0) üçü de boş döner: eski sistemden aktarımla çakışmazlar.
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
      FRatesAt: UInt64;
      FSchedule: TBookingSchedule;
      FStopEvent: TEvent;
    /// İşi kendi bağlantısıyla çalıştırır. Hata loglanır, dışarı çıkmaz; False döner.
    function RunJob(const AName: string; const AWork: TProc<TFDConnection>): Boolean;
    procedure SetConnection(AConnection: TFDConnection);
    procedure ExpireOptions;
    procedure FillRates;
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
  uApiStoredProc;

const
  C_TICK_MS       = 15 * 1000;
  C_EXPIRE_MS     = 2 * 60 * 1000;
  C_RATES_MS      = 30 * 60 * 1000;
  // Denetimin farkları tabloda tutulmaz; ilk C_MAX_LOGGED fark log'a yazılır.
  C_MAX_LOGGED    = 20;
  C_MAX_FAILURES  = 3;
  C_SQL_CONFLICT  = 50409;
  C_SCHEMA        = 'booking';
  C_PROC_EXPIRE   = 'ExpireOptions';
  C_PROC_RATES    = 'FillBookingRates';
  C_PROC_HOTELS   = 'GetAuditHotels';
  C_PROC_COMPARE  = 'CompareAllotments';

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
    if not Terminated then
    begin
      if FAuditHotels.Count > 0 then
        AuditNextHotel
      else if TBookingSchedule.IsAuditDue(Now, FAuditDay) then
        StartAudit
      else
        FStopEvent.WaitFor(C_TICK_MS);
    end;
  end;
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
