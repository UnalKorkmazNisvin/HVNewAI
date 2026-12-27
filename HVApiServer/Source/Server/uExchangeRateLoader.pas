unit uExchangeRateLoader;

interface

uses
  System.Classes,
  System.SyncObjs;

type
  /// Merkez Bankası kurlarının günlük alımı. Servisle birlikte başlar ve durur.
  ///
  /// Her turda [system].[GetMissingExchangeRateDays] eksik iş günlerini verir; her günün bülteni tcmb.gov.tr'den
  /// alınır ve [system].[SaveExchangeRateBulletin] ile yazılır (XML'i yordam çözer). İlk çalışmada geçmiş günler
  /// de böyle dolar. Alımı kapatmak için: sistem parametresi ExchangeRatesFrom = 0.
  ///
  /// Günler yeniden eskiye alınır. HTTP 404 tek başına "o gün bülten yok" demek değildir (site arızası, adres
  /// değişikliği): gün, yalnızca aynı turda daha yeni bir günün bülteni alınabildiyse yayımlanmadı diye kapatılır ve
  /// loglanır. Kapatılmayan gün eksik kalır, sonraki turlarda yeniden sorulur; o gün kapanana kadar sonraki satış
  /// tarihlerinin kuru kesinleşmez ([system].[ExchangeRatesReadyTo]).
  ///
  /// Alınamayan ya da yazılamayan gün ötekileri engellemez. Art arda C_MAX_FAILURES gün alınamazsa siteye
  /// ulaşılamıyordur, tur biter. Hatalı ilk tur bir kez loglanır, düzelince bir kez daha loglanır.
  TExchangeRateLoader = class(TThread)
  strict private
    class var FInstance: TExchangeRateLoader;
    FFailed: Boolean;
    FStopEvent: TEvent;
    procedure LoadMissingDays;
    /// Eksik iş günleri, eskiden yeniye.
    function MissingDays: TArray<TDate>;
    /// Bir günü alıp yazar. ASiteAnswers: bu turda bir bülten alındı mı; alınınca True yapılır.
    function LoadDay(ADay: TDate; var ASiteAnswers: Boolean): Boolean;
    procedure SaveDay(ADay: TDate; const ABulletin: string);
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
  FireDAC.Comp.Client,
  FireDAC.Stan.Param,
  uApiDatabase,
  uApiLog,
  uApiStoredProc;

type
  EExchangeRateLoader = class(Exception);

const
  C_INTERVAL_MS        = 30 * 60 * 1000;
  C_PAUSE_MS           = 500;
  // Süreler kısa tutulur: servis dururken süren isteğin bitmesi beklenir.
  C_CONNECT_TIMEOUT_MS = 5000;
  C_SEND_TIMEOUT_MS    = 5000;
  C_READ_TIMEOUT_MS    = 10000;
  C_MAX_FAILURES       = 3;
  C_MAX_DAYS           = 5000;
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
  LDays: TArray<TDate>;
  LFailures: Integer;
  LFirstError: string;
  LIndex: Integer;
  LInARow: Integer;
  LSaved: Integer;
  LSiteAnswers: Boolean;
begin
  LFailures    := 0;
  LFirstError  := '';
  LInARow      := 0;
  LSaved       := 0;
  LSiteAnswers := False;
  try
    LDays  := MissingDays;
    LIndex := High(LDays);
    while (LIndex >= 0) and (LInARow < C_MAX_FAILURES) and not Terminated do
    begin
      try
        if LoadDay(LDays[LIndex], LSiteAnswers) then
          Inc(LSaved);
        LInARow := 0;
      except
        on E: Exception do
        begin
          Inc(LFailures);
          Inc(LInARow);
          if LFirstError = '' then
            LFirstError := FormatDateTime('yyyy-mm-dd', LDays[LIndex]) + ': ' + E.ClassName + ': ' + E.Message;
        end;
      end;
      Dec(LIndex);
      // Siteyi yormamak için istekler arasında beklenir (servis dururken beklenmez).
      FStopEvent.WaitFor(C_PAUSE_MS);
    end;
  except
    on E: Exception do
    begin
      Inc(LFailures);
      LFirstError := E.ClassName + ': ' + E.Message;
    end;
  end;
  if LSaved > 0 then
    TApiLog.Info(Format('Exchange rates: %d day(s) loaded.', [LSaved]));
  if (LFailures > 0) and not FFailed then
    TApiLog.Error(Format('Exchange rates: %d day(s) failed; they will be tried again. First error: %s',
      [LFailures, LFirstError]))
  else if (LFailures = 0) and FFailed and not Terminated then
    TApiLog.Info('Exchange rates: loading works again.');
  if not Terminated then
    FFailed := LFailures > 0;
end;

function TExchangeRateLoader.MissingDays: TArray<TDate>;
var
  LConnection: TFDConnection;
  LDays: TList<TDate>;
  LProc: TFDStoredProc;
begin
  LDays := TList<TDate>.Create;
  try
    LConnection := TApiDatabase.NewConnection;
    try
      LProc := TApiStoredProc.New(LConnection, C_SCHEMA, C_PROC_MISSING);
      try
        TApiStoredProc.Param(LProc, 'MaxDays').Value := C_MAX_DAYS;
        LProc.Open;
        while not LProc.Eof do
        begin
          LDays.Add(LProc.FieldByName('RateDate').AsDateTime);
          LProc.Next;
        end;
      finally
        LProc.Free;
      end;
    finally
      LConnection.Free;
    end;
    Result := LDays.ToArray;
  finally
    LDays.Free;
  end;
end;

function TExchangeRateLoader.LoadDay(ADay: TDate; var ASiteAnswers: Boolean): Boolean;
var
  LBulletin: string;
begin
  LBulletin := Download(ADay);
  Result    := (LBulletin <> '') or ASiteAnswers;
  if Result then
  begin
    SaveDay(ADay, LBulletin);
    // Yazılabilen bülten, sitenin doğru yanıt verdiğini gösterir (200 dönen bir hata sayfasını yordam reddeder).
    if LBulletin <> '' then
      ASiteAnswers := True
    else
      TApiLog.Info(Format('Exchange rates: no bulletin was published on %s.', [FormatDateTime('yyyy-mm-dd', ADay)]));
  end;
end;

procedure TExchangeRateLoader.SaveDay(ADay: TDate; const ABulletin: string);
var
  LConnection: TFDConnection;
  LProc: TFDStoredProc;
begin
  LConnection := TApiDatabase.NewConnection;
  try
    LProc := TApiStoredProc.New(LConnection, C_SCHEMA, C_PROC_SAVE);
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
  finally
    LConnection.Free;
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
    LClient.SendTimeout       := C_SEND_TIMEOUT_MS;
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
