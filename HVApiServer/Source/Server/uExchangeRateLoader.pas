unit uExchangeRateLoader;

interface

uses
  System.Classes,
  System.SyncObjs,
  FireDAC.Comp.Client;

type
  /// Merkez Bankası kurlarının günlük alımı. Servisle birlikte başlar ve durur.
  ///
  /// Her turda [system].[GetMissingExchangeRateDays] eksik iş günlerini verir; her günün bülteni tcmb.gov.tr'den
  /// alınır ve [system].[SaveExchangeRateBulletin] ile yazılır (XML'i yordam çözer). İlk çalışmada geçmiş günler
  /// de böyle dolar. Bülteni olmayan geçmiş gün (resmi tatil, HTTP 404) yayımlanmadı diye yazılır ve bir daha
  /// sorulmaz; bugünün bülteni henüz yoksa sonraki turda yeniden denenir. Alımı kapatmak için: sistem parametresi
  /// ExchangeRatesFrom = 0.
  ///
  /// Hata döngüyü durdurmaz: siteye ya da veritabanına ulaşılamazsa tur biter, ilk hata loglanır ve düzelince bir
  /// kez daha loglanır.
  TExchangeRateLoader = class(TThread)
  strict private
    class var FInstance: TExchangeRateLoader;
    FFailed: Boolean;
    FStopEvent: TEvent;
    procedure LoadMissingDays;
    /// Bir grup günü alır; yazılan gün sayısını döndürür (0: yapılacak iş kalmadı ya da ilerlenemiyor).
    function LoadBatch(AConnection: TFDConnection): Integer;
    function LoadDay(AConnection: TFDConnection; ADay: TDate; AIsToday: Boolean): Boolean;
    procedure SaveDay(AConnection: TFDConnection; ADay: TDate; const ABulletin: string);
    /// Bülten yoksa (HTTP 404) boş metin döner; başka her hata exception'dır.
    class function Download(ADay: TDate): string; static;
  protected
    procedure Execute; override;
    procedure TerminatedSet; override;
  public
    constructor Create;
    destructor Destroy; override;
    /// Döngüyü başlatır (zaten çalışıyorsa bir şey yapmaz).
    class procedure Launch; static;
    /// Döngüyü durdurur ve sürmekte olan isteğin bitmesini bekler.
    class procedure Shutdown; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Net.HttpClient,
  System.Variants,
  FireDAC.Stan.Param,
  uApiDatabase,
  uApiLog,
  uApiStoredProc;

type
  EExchangeRateLoader = class(Exception);

const
  C_INTERVAL_MS        = 30 * 60 * 1000;
  C_PAUSE_MS           = 500;
  C_CONNECT_TIMEOUT_MS = 10000;
  C_READ_TIMEOUT_MS    = 20000;
  C_HTTP_OK            = 200;
  C_HTTP_NOT_FOUND     = 404;
  C_URL                = 'https://www.tcmb.gov.tr/kurlar/%s/%s.xml';
  C_SCHEMA             = 'system';
  C_PROC_MISSING       = 'GetMissingExchangeRateDays';
  C_PROC_SAVE          = 'SaveExchangeRateBulletin';

{ TExchangeRateLoader }

constructor TExchangeRateLoader.Create;
begin
  inherited Create(True);
  FreeOnTerminate := False;
  // Elle sıfırlanan olay: yalnızca durdurma için kurulur, bekleyen her noktayı hemen bırakır.
  FStopEvent := TEvent.Create(nil, True, False, '');
end;

destructor TExchangeRateLoader.Destroy;
begin
  // inherited Terminate + WaitFor yapar (TerminatedSet olayı kurar); olay ondan sonra serbest kalır.
  inherited;
  FStopEvent.Free;
end;

class procedure TExchangeRateLoader.Launch;
begin
  if FInstance <> nil then
    Exit;
  FInstance := TExchangeRateLoader.Create;
  FInstance.Start;
end;

class procedure TExchangeRateLoader.Shutdown;
begin
  FreeAndNil(FInstance);
end;

procedure TExchangeRateLoader.TerminatedSet;
begin
  inherited;
  FStopEvent.SetEvent;
end;

procedure TExchangeRateLoader.Execute;
begin
  NameThreadForDebugging('ExchangeRateLoader');
  while not Terminated do
  begin
    LoadMissingDays;
    if not Terminated then
      FStopEvent.WaitFor(C_INTERVAL_MS);
  end;
end;

procedure TExchangeRateLoader.LoadMissingDays;
var
  LConnection: TFDConnection;
  LSaved: Integer;
  LTotal: Integer;
begin
  LTotal := 0;
  try
    LConnection := TApiDatabase.NewConnection;
    try
      repeat
        LSaved := LoadBatch(LConnection);
        Inc(LTotal, LSaved);
      until (LSaved = 0) or Terminated;
    finally
      LConnection.Free;
    end;
    if FFailed then
    begin
      FFailed := False;
      TApiLog.Info('Exchange rates: loading works again.');
    end;
  except
    on E: Exception do
    begin
      if not FFailed then
        TApiLog.Error('Exchange rates: loading failed: ' + E.ClassName + ': ' + E.Message);
      FFailed := True;
    end;
  end;
  if LTotal > 0 then
    TApiLog.Info(Format('Exchange rates: %d day(s) loaded.', [LTotal]));
end;

function TExchangeRateLoader.LoadBatch(AConnection: TFDConnection): Integer;
var
  LDay: TPair<TDate, Boolean>;
  LDays: TList<TPair<TDate, Boolean>>;
  LProc: TFDStoredProc;
begin
  Result := 0;
  LDays  := TList<TPair<TDate, Boolean>>.Create;
  try
    LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_MISSING);
    try
      LProc.Open;
      while not LProc.Eof do
      begin
        LDays.Add(TPair<TDate, Boolean>.Create(LProc.FieldByName('RateDate').AsDateTime,
          LProc.FieldByName('IsToday').AsBoolean));
        LProc.Next;
      end;
    finally
      LProc.Free;
    end;
    for LDay in LDays do
    begin
      if not Terminated then
      begin
        if LoadDay(AConnection, LDay.Key, LDay.Value) then
          Inc(Result);
        // Siteyi yormamak için istekler arasında beklenir (servis dururken beklenmez).
        FStopEvent.WaitFor(C_PAUSE_MS);
      end;
    end;
  finally
    LDays.Free;
  end;
end;

function TExchangeRateLoader.LoadDay(AConnection: TFDConnection; ADay: TDate; AIsToday: Boolean): Boolean;
var
  LBulletin: string;
begin
  LBulletin := Download(ADay);
  Result    := (LBulletin <> '') or not AIsToday;
  if Result then
  begin
    try
      SaveDay(AConnection, ADay, LBulletin);
    except
      on E: Exception do
      begin
        // Okunamayan bülten sonraki günlerin alımını engellemez; gün eksik kalır ve sonraki turda yeniden denenir.
        TApiLog.Error(Format('Exchange rates: %s cannot be saved: %s: %s',
          [FormatDateTime('yyyy-mm-dd', ADay), E.ClassName, E.Message]));
        Result := False;
      end;
    end;
  end;
end;

procedure TExchangeRateLoader.SaveDay(AConnection: TFDConnection; ADay: TDate; const ABulletin: string);
var
  LProc: TFDStoredProc;
begin
  LProc := TApiStoredProc.New(AConnection, C_SCHEMA, C_PROC_SAVE);
  try
    TApiStoredProc.Param(LProc, 'RateDate').Value := ADay;
    if ABulletin = '' then
      TApiStoredProc.Param(LProc, 'Bulletin').Value := Null
    else
      TApiStoredProc.Param(LProc, 'Bulletin').Value := ABulletin;
    LProc.Open;
    TApiLog.Debug(Format('Exchange rates: %s saved. Currencies=%d',
      [FormatDateTime('yyyy-mm-dd', ADay), LProc.Fields[0].AsInteger]));
  finally
    LProc.Free;
  end;
end;

class function TExchangeRateLoader.Download(ADay: TDate): string;
var
  LClient: THTTPClient;
  LResponse: IHTTPResponse;
  LUrl: string;
begin
  Result  := '';
  LUrl    := Format(C_URL, [FormatDateTime('yyyymm', ADay), FormatDateTime('ddmmyyyy', ADay)]);
  LClient := THTTPClient.Create;
  try
    LClient.ConnectionTimeout := C_CONNECT_TIMEOUT_MS;
    LClient.ResponseTimeout   := C_READ_TIMEOUT_MS;
    LResponse := LClient.Get(LUrl);
    if LResponse.StatusCode = C_HTTP_OK then
    begin
      Result := LResponse.ContentAsString(TEncoding.UTF8);
      if Result = '' then
        raise EExchangeRateLoader.CreateFmt('%s returned an empty answer', [LUrl]);
    end
    else if LResponse.StatusCode <> C_HTTP_NOT_FOUND then
      raise EExchangeRateLoader.CreateFmt('%s returned HTTP %d', [LUrl, LResponse.StatusCode]);
  finally
    // Yanıt nesnesi istemciden önce bırakılır.
    LResponse := nil;
    LClient.Free;
  end;
end;

end.
