unit uTestScreenDefs;

interface

uses
  FireDAC.Comp.Client;

type
  /// Testlerde ekran tanımlarını (TScreenDefs) veritabanından yükler: [system].[GetScreenDefs] ->
  /// sunucunun JSON'u (TScreenDefsRepository) -> masaüstünün çözümleyicisi (TScreenDefs.LoadFromJson). Masaüstü
  /// ile aynı yoldan geçtiği için yordam, sunucu ve istemci birlikte sınanır. Bağlantı HV_TEST_DB ortam
  /// değişkeninden gelir; tanımlı değilse yüklenmez ve ASkipReason doldurulur.
  TTestScreenDefs = class
  strict private
    class var FTried: Boolean;
    class var FLoaded: Boolean;
    class var FSkipReason: string;
  public
    /// HV_TEST_DB bağlantısı; değişken yoksa nil döner ve ASkipReason doldurulur. Çağıran serbest bırakır.
    class function NewConnection(out ASkipReason: string): TFDConnection; static;
    /// Tanımları bir kez yükler. Yüklenemezse (veritabanı yok) False.
    class function TryLoad(out ASkipReason: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  FireDAC.Phys,
  FireDAC.Phys.MSSQL,
  FireDAC.ConsoleUI.Wait,
  uScreenDefs,
  uScreenDefsRepository;

const
  C_ENV_TEST_DB = 'HV_TEST_DB';
  C_DRIVER_ID   = 'MSSQL';
  C_TEST_USER   = 1;   // [system].[GetScreenDefs] yalnızca > 0 olmasını ister; kullanıcı kaydı aranmaz

class function TTestScreenDefs.NewConnection(out ASkipReason: string): TFDConnection;
var
  LPart: string;
  LSettings: string;
begin
  Result      := nil;
  ASkipReason := '';
  LSettings   := GetEnvironmentVariable(C_ENV_TEST_DB);
  if LSettings = '' then
  begin
    ASkipReason := C_ENV_TEST_DB + ' is not set; database tests skipped.';
    WriteLn('[Integration] ' + ASkipReason);
    Exit;
  end;
  Result := TFDConnection.Create(nil);
  try
    Result.LoginPrompt := False;
    Result.Params.DriverID := C_DRIVER_ID;
    for LPart in LSettings.Split([';']) do
    begin
      if Trim(LPart) <> '' then
        Result.Params.Add(Trim(LPart));
    end;
    Result.Params.Values['ApplicationName'] := 'HVTests';
    Result.Connected := True;
  except
    Result.Free;
    raise;
  end;
end;

class function TTestScreenDefs.TryLoad(out ASkipReason: string): Boolean;
var
  LConnection: TFDConnection;
  LRepository: TScreenDefsRepository;
begin
  if not FTried then
  begin
    FTried      := True;
    LConnection := NewConnection(FSkipReason);
    if LConnection <> nil then
    try
      LRepository := TScreenDefsRepository.Create(LConnection);
      try
        TScreenDefs.LoadFromJson(LRepository.ScreensJson(C_TEST_USER));
        FLoaded := True;
      finally
        LRepository.Free;
      end;
    finally
      LConnection.Free;
    end;
  end;
  ASkipReason := FSkipReason;
  Result      := FLoaded;
end;

end.
