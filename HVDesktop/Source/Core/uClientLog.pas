unit uClientLog;

interface

type
  /// Thread-safe istemci logu: %AppData%\HappyVerse\Desktop\Logs\client-yyyymmdd.log
  /// Parola ve token değerleri loglanmaz.
  TClientLog = class
  strict private
    class var FLock: TObject;
    class procedure Write(const ALevel: string; const AMessage: string); static;
  public
    class constructor Create;
    class destructor Destroy;
    class procedure Info(const AMessage: string); static;
    class procedure Error(const AMessage: string); static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  uClientPaths;

class constructor TClientLog.Create;
begin
  FLock := TObject.Create;
end;

class destructor TClientLog.Destroy;
begin
  FLock.Free;
end;

class procedure TClientLog.Write(const ALevel: string; const AMessage: string);
var
  LBytes: TBytes;
  LFileName: string;
  LFolder: string;
  LMode: Word;
  LStream: TFileStream;
begin
  // pid: aynı Windows oturumunda açılan istemciler aynı dosyaya yazar; satırlar süreç numarasıyla ayrılır.
  LBytes := TEncoding.UTF8.GetBytes(Format('%s [%s] [pid:%d] %s'#13#10,
    [FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now), ALevel, GetCurrentProcessId, AMessage]));
  TMonitor.Enter(FLock);
  try
    try
      LFolder := ClientDataFolder + 'Logs' + PathDelim;
      ForceDirectories(LFolder);
      LFileName := LFolder + 'client-' + FormatDateTime('yyyymmdd', Date) + '.log';
      if FileExists(LFileName) then
        LMode := fmOpenWrite or fmShareDenyWrite
      else
        LMode := fmCreate or fmShareDenyWrite;
      LStream := TFileStream.Create(LFileName, LMode);
      try
        LStream.Seek(0, soEnd);
        LStream.WriteBuffer(LBytes, Length(LBytes));
      finally
        LStream.Free;
      end;
    except
      on E: Exception do
        // Log yazılamaması uygulamayı durdurmamalı; hata debug çıkışına bırakılır.
        OutputDebugString(PChar('TClientLog: ' + E.Message));
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

class procedure TClientLog.Info(const AMessage: string);
begin
  Write('INFO', AMessage);
end;

class procedure TClientLog.Error(const AMessage: string);
begin
  Write('ERROR', AMessage);
end;

end.
