unit uMobileLog;

// Mobil log: platform günlüğü (Android logcat / iOS konsol, FMX.Types.Log) ve günlük dosya
// (Logs\mobile-yyyymmdd.log). Parola, token ve kişisel veri yazılmaz. Birden çok thread yazabilir.

interface

type
  TMobileLog = class
  strict private
    class var FLock: TObject;
    class procedure Write(const ALevel: string; const AMessage: string); static;
  public
    class constructor Create;
    class destructor Destroy;
    class procedure Info(const AMessage: string); static;
    class procedure Warn(const AMessage: string); static;
    class procedure Error(const AMessage: string); static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  FMX.Types,
  uMobilePaths;

const
  C_LOG_PREFIX = 'mobile-';
  C_LOG_EXT    = '.log';

class constructor TMobileLog.Create;
begin
  FLock := TObject.Create;
end;

class destructor TMobileLog.Destroy;
begin
  FLock.Free;
end;

class procedure TMobileLog.Write(const ALevel: string; const AMessage: string);
var
  LFile: string;
  LLine: string;
begin
  LLine := Format('%s [%s] %s', [FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now), ALevel, AMessage]);
  Log.d('HV ' + LLine);
  TMonitor.Enter(FLock);
  try
    LFile := TPath.Combine(TMobilePaths.LogFolder, C_LOG_PREFIX + FormatDateTime('yyyymmdd', Date) + C_LOG_EXT);
    try
      TFile.AppendAllText(LFile, LLine + sLineBreak, TEncoding.UTF8);
    except
      // Log yazılamaması uygulamayı durdurmaz (disk dolu vb.); platform günlüğüne yazıldı.
      on E: Exception do
        Log.d('HV log file error: ' + E.Message);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

class procedure TMobileLog.Info(const AMessage: string);
begin
  Write('INFO', AMessage);
end;

class procedure TMobileLog.Warn(const AMessage: string);
begin
  Write('WARN', AMessage);
end;

class procedure TMobileLog.Error(const AMessage: string);
begin
  Write('ERROR', AMessage);
end;

end.
