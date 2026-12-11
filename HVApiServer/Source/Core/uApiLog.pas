unit uApiLog;

interface

type
  TApiLogLevel = (llDebug, llInfo, llWarn, llError);

  /// Thread-safe dosya logu: %ProgramData%\HappyVerse\ApiServer\Logs\<exe>-yyyymmdd.log
  /// Parola, token ve hash değerleri bu loga yazılmaz.
  TApiLog = class
  strict private
    class var FLock: TObject;
    class var FMinLevel: TApiLogLevel;
    class procedure Append(const AFileName: string; const ALine: string); static;
    class procedure Write(ALevel: TApiLogLevel; const AMessage: string); static;
  public
    class constructor Create;
    class destructor Destroy;
    class procedure SetMinLevel(const ALevelName: string); static;
    class procedure Debug(const AMessage: string); static;
    class procedure Info(const AMessage: string); static;
    class procedure Warn(const AMessage: string); static;
    class procedure Error(const AMessage: string); static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  uApiConsts;

const
  C_LEVEL_NAMES: array [TApiLogLevel] of string = ('DEBUG', 'INFO', 'WARN', 'ERROR');

class constructor TApiLog.Create;
begin
  FLock     := TObject.Create;
  FMinLevel := llInfo;
end;

class destructor TApiLog.Destroy;
begin
  FLock.Free;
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

class procedure TApiLog.Append(const AFileName: string; const ALine: string);
var
  LBytes: TBytes;
  LMode: Word;
  LStream: TFileStream;
begin
  LBytes := TEncoding.UTF8.GetBytes(ALine);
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

class procedure TApiLog.Write(ALevel: TApiLogLevel; const AMessage: string);
var
  LFileName: string;
  LLine: string;
begin
  if ALevel < FMinLevel then
    Exit;
  LLine := Format('%s [%s] [tid:%d] %s'#13#10,
    [FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now), C_LEVEL_NAMES[ALevel], GetCurrentThreadId, AMessage]);
  LFileName := ApiLogFolder + ChangeFileExt(ExtractFileName(ParamStr(0)), '') + '-' +
    FormatDateTime('yyyymmdd', Date) + '.log';
  TMonitor.Enter(FLock);
  try
    try
      ForceDirectories(ApiLogFolder);
      Append(LFileName, LLine);
    except
      on E: Exception do
        // Log yazılamaması isteği ya da servisi düşürmemeli; hata Windows debug çıkışına bırakılır.
        OutputDebugString(PChar('TApiLog: ' + E.Message));
    end;
  finally
    TMonitor.Exit(FLock);
  end;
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
