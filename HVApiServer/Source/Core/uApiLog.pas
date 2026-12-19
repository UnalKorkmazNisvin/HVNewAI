unit uApiLog;

interface

uses
  System.SysUtils;

type
  TApiLogLevel = (llDebug, llInfo, llWarn, llError);

  /// Thread-safe dosya logu: %ProgramData%\HappyVerse\ApiServer\Logs\<exe>-yyyymmdd.log
  /// Parola, token ve hash değerleri bu loga yazılmaz.
  ///
  /// Yazım kuyrukludur (Ö6, 19.12.2026): satırlar bellekte toplanır ve arka plan thread'i yarım saniyede bir
  /// (ERROR satırında hemen) toplu yazar; isteği yapan thread dosya beklemez. Servis kapanırken kuyruk boşaltılır.
  /// Geçerli isteğin kimliği (TApiLog.SetRequestID; uApiRequestLog middleware'i verir) satıra [rid:...] olarak
  /// eklenir. Configure ile saklama süresi verilirse daha eski log dosyaları günde bir silinir.
  TApiLog = class
  strict private
    class var FMinLevel: TApiLogLevel;
    class procedure Write(ALevel: TApiLogLevel; const AMessage: string); static;
  public
    class constructor Create;
    class destructor Destroy;
    class procedure SetMinLevel(const ALevelName: string); static;
    /// Seviye ve saklama süresi (gün; 0 = dosyalar silinmez). Servis açılırken bir kez çağrılır.
    class procedure Configure(const ALevelName: string; ARetentionDays: Integer); static;
    class procedure Debug(const AMessage: string); static;
    class procedure Info(const AMessage: string); static;
    class procedure Warn(const AMessage: string); static;
    class procedure Error(const AMessage: string); static;
    /// Kuyruktaki satırları bekletmeden yazar (kapanış ve testler).
    class procedure Flush; static;
    /// Geçerli thread'in istek kimliği; boşsa satırda gösterilmez. İstek bitince boşaltılmalıdır.
    class procedure SetRequestID(const AValue: string); static;
    class function RequestID: string; static;
    /// AFileName (<ad>-yyyymmdd.log) saklama süresini aştı mı? Tarih okunamayan dosya hiçbir zaman eski sayılmaz.
    /// ARetentionDays <= 0 ise False.
    class function IsExpired(const AFileName: string; AToday: TDate; ARetentionDays: Integer): Boolean; static;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.SyncObjs,
  System.DateUtils,
  System.IOUtils,
  System.Generics.Collections,
  uApiConsts;

type
  TLogEntry = record
    FileName: string;
    Line: string;
  end;

  /// Kuyruğu dosyaya yazan arka plan thread'i. Hata olursa satırlar düşer; log yazılamaması servisi durdurmaz.
  TLogWriter = class(TThread)
  strict private
    FWake: TEvent;
    FLastCleanup: TDate;
    procedure Cleanup;
  protected
    procedure Execute; override;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Wake;
  end;

const
  C_LEVEL_NAMES: array [TApiLogLevel] of string = ('DEBUG', 'INFO', 'WARN', 'ERROR');
  C_FLUSH_INTERVAL_MS = 500;
  C_FILE_DATE_FORMAT  = 'yyyymmdd';
  C_FILE_DATE_LENGTH  = 8;
  C_FILE_EXTENSION    = '.log';
  C_MAX_PENDING       = 100000;   // diske yazılamıyorsa bellek sınırsız büyümesin; fazlası atılır

threadvar
  GRequestID: string;

var
  GLock: TObject;          // kuyruk ve thread
  GWriteLock: TObject;     // dosyaya yazım: aynı anda tek boşaltma (Flush ile thread çakışmasın)
  GRetentionDays: Integer;
  GPending: TList<TLogEntry>;
  GWriter: TLogWriter;

function LogBaseName: string;
begin
  Result := ChangeFileExt(ExtractFileName(ParamStr(0)), '');
end;

procedure AppendText(const AFileName: string; const AText: string);
var
  LBytes: TBytes;
  LMode: Word;
  LStream: TFileStream;
begin
  LBytes := TEncoding.UTF8.GetBytes(AText);
  if FileExists(AFileName) then
    LMode := fmOpenWrite or fmShareDenyWrite
  else
    LMode := fmCreate or fmShareDenyWrite;
  LStream := TFileStream.Create(AFileName, LMode);
  try
    LStream.Seek(0, soEnd);
    LStream.WriteBuffer(LBytes, Length(LBytes));
  finally
    LStream.Free;
  end;
end;

// Kuyruktan alınan satırları dosya dosya yazar (aynı dosyanın ardışık satırları tek seferde).
procedure WriteBatch(const ABatch: TArray<TLogEntry>);
var
  LBuilder: TStringBuilder;
  LFile: string;
  LIndex: Integer;
begin
  LBuilder := TStringBuilder.Create;
  try
    LIndex := 0;
    while LIndex < Length(ABatch) do
    begin
      LFile := ABatch[LIndex].FileName;
      LBuilder.Clear;
      while (LIndex < Length(ABatch)) and (ABatch[LIndex].FileName = LFile) do
      begin
        LBuilder.Append(ABatch[LIndex].Line);
        Inc(LIndex);
      end;
      try
        ForceDirectories(ExtractFilePath(LFile));
        AppendText(LFile, LBuilder.ToString);
      except
        on E: Exception do
          // Log yazılamaması isteği ya da servisi düşürmemeli; hata Windows debug çıkışına bırakılır.
          OutputDebugString(PChar('TApiLog: ' + E.Message));
      end;
    end;
  finally
    LBuilder.Free;
  end;
end;

// Kuyruğu boşaltır. Aynı anda tek boşaltma çalışır (thread ve Flush aynı dosyaya birlikte yazmasın).
procedure DrainPending;
var
  LBatch: TArray<TLogEntry>;
begin
  TMonitor.Enter(GWriteLock);
  try
    TMonitor.Enter(GLock);
    try
      if (GPending = nil) or (GPending.Count = 0) then
        Exit;
      LBatch := GPending.ToArray;
      GPending.Clear;
    finally
      TMonitor.Exit(GLock);
    end;
    WriteBatch(LBatch);
  finally
    TMonitor.Exit(GWriteLock);
  end;
end;

{ TLogWriter }

constructor TLogWriter.Create;
begin
  FWake := TEvent.Create(nil, False, False, '');
  inherited Create(False);
end;

destructor TLogWriter.Destroy;
begin
  inherited;   // Terminate + WaitFor
  FWake.Free;
end;

procedure TLogWriter.Wake;
begin
  FWake.SetEvent;
end;

procedure TLogWriter.Cleanup;
var
  LFile: string;
  LRetention: Integer;
begin
  if FLastCleanup = Date then
    Exit;
  FLastCleanup := Date;
  LRetention := GRetentionDays;
  if LRetention <= 0 then
    Exit;
  try
    if not TDirectory.Exists(ApiLogFolder) then
      Exit;
    for LFile in TDirectory.GetFiles(ApiLogFolder, LogBaseName + '-*' + C_FILE_EXTENSION) do
    begin
      if TApiLog.IsExpired(LFile, Date, LRetention) then
        System.SysUtils.DeleteFile(LFile);
    end;
  except
    on E: Exception do
      OutputDebugString(PChar('TApiLog cleanup: ' + E.Message));
  end;
end;

procedure TLogWriter.Execute;
begin
  while not Terminated do
  begin
    FWake.WaitFor(C_FLUSH_INTERVAL_MS);
    DrainPending;
    Cleanup;
  end;
  DrainPending;
end;

{ TApiLog }

class constructor TApiLog.Create;
begin
  GLock      := TObject.Create;
  GWriteLock := TObject.Create;
  FMinLevel  := llInfo;
  GPending   := TList<TLogEntry>.Create;
end;

class destructor TApiLog.Destroy;
begin
  if GWriter <> nil then
  begin
    GWriter.Terminate;
    GWriter.Wake;
    FreeAndNil(GWriter);   // WaitFor: thread kuyruğu boşaltıp çıkar
  end;
  DrainPending;
  FreeAndNil(GPending);
  FreeAndNil(GWriteLock);
  FreeAndNil(GLock);
end;

class procedure TApiLog.SetMinLevel(const ALevelName: string);
var
  LLevel: TApiLogLevel;
begin
  for LLevel := Low(TApiLogLevel) to High(TApiLogLevel) do
  begin
    if SameText(C_LEVEL_NAMES[LLevel], Trim(ALevelName)) then
      FMinLevel := LLevel;
  end;
end;

class procedure TApiLog.Configure(const ALevelName: string; ARetentionDays: Integer);
begin
  SetMinLevel(ALevelName);
  GRetentionDays := ARetentionDays;
end;

class procedure TApiLog.SetRequestID(const AValue: string);
begin
  GRequestID := AValue;
end;

class function TApiLog.RequestID: string;
begin
  Result := GRequestID;
end;

class function TApiLog.IsExpired(const AFileName: string; AToday: TDate; ARetentionDays: Integer): Boolean;
var
  LDate: TDateTime;
  LName: string;
  LText: string;
begin
  Result := False;
  if ARetentionDays <= 0 then
    Exit;
  LName := ChangeFileExt(ExtractFileName(AFileName), '');
  if Length(LName) < C_FILE_DATE_LENGTH then
    Exit;
  LText := Copy(LName, Length(LName) - C_FILE_DATE_LENGTH + 1, C_FILE_DATE_LENGTH);
  if not TryEncodeDate(StrToIntDef(Copy(LText, 1, 4), 0), StrToIntDef(Copy(LText, 5, 2), 0),
    StrToIntDef(Copy(LText, 7, 2), 0), LDate) then
    Exit;
  Result := Trunc(AToday) - Trunc(LDate) > ARetentionDays;
end;

class procedure TApiLog.Write(ALevel: TApiLogLevel; const AMessage: string);
var
  LEntry: TLogEntry;
  LRequest: string;
begin
  if ALevel < FMinLevel then
    Exit;
  LRequest := '';
  if GRequestID <> '' then
    LRequest := ' [rid:' + GRequestID + ']';
  LEntry.Line := Format('%s [%s] [tid:%d]%s %s'#13#10,
    [FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now), C_LEVEL_NAMES[ALevel], GetCurrentThreadId, LRequest, AMessage]);
  LEntry.FileName := ApiLogFolder + LogBaseName + '-' + FormatDateTime(C_FILE_DATE_FORMAT, Date) + C_FILE_EXTENSION;
  TMonitor.Enter(GLock);
  try
    if GPending = nil then
      Exit;
    if GPending.Count < C_MAX_PENDING then
      GPending.Add(LEntry);
    if GWriter = nil then
      GWriter := TLogWriter.Create;
  finally
    TMonitor.Exit(GLock);
  end;
  if ALevel = llError then
    GWriter.Wake;
end;

class procedure TApiLog.Flush;
begin
  DrainPending;
end;

class procedure TApiLog.Debug(const AMessage: string);
begin
  Write(llDebug, AMessage);
end;

class procedure TApiLog.Info(const AMessage: string);
begin
  Write(llInfo, AMessage);
end;

class procedure TApiLog.Warn(const AMessage: string);
begin
  Write(llWarn, AMessage);
end;

class procedure TApiLog.Error(const AMessage: string);
begin
  Write(llError, AMessage);
end;

end.
