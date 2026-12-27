unit uExchangeRateLoader;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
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
  /// Alınamayan ya da yazılamayan gün ötekileri engellemez: sonraki turlarda en sona bırakılır. Art arda
  /// C_MAX_FAILURES gün hata verirse ya da hiç bülten alınamadan C_MAX_NOT_FOUND gün 404 dönerse tur biter.
  /// Her farklı hata bir kez loglanır; hata veren günlerin hepsi alınınca bir kez "yeniden çalışıyor" yazılır.
  TExchangeRateLoader = class(TThread)
  strict private
    class var FInstance: TExchangeRateLoader;
    var
      FFailedDays: TList<TDate>;
      FLoggedErrors: TStringList;
      FStopEvent: TEvent;
    procedure LoadMissingDays;
    /// Eksik iş günleri, eskiden yeniye.
    function MissingDays: TArray<TDate>;
    /// Denenecek sıra: yeniden eskiye; önceki turlarda hata verenler en sonda, en eski hatalı önce.
    function OrderedDays: TArray<TDate>;
    /// Bir günü alıp yazar; gün kapandıysa True. ANewest: bu turda bülteni alınan en yeni gün (0: henüz yok).
    function LoadDay(ADay: TDate; var ANewest: TDate): Boolean;
    /// Aynı hata yalnızca ilk görüldüğünde loglanır.
    procedure LogOnce(const AWhat: string; AError: Exception);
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
  // En uzun bayram kapanışındaki iş günü sayısından büyüktür.
  C_MAX_NOT_FOUND      = 10;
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
  FStopEvent    := TEvent.Create(nil, True, False, '');
  FFailedDays   := TList<TDate>.Create;
  FLoggedErrors := TStringList.Create;
end;

destructor TExchangeRateLoader.Destroy;
begin
  // inherited Terminate + WaitFor yapar (TerminatedSet olayı kurar); alanlar ondan sonra serbest kalır.
  inherited;
  FLoggedErrors.Free;
  FFailedDays.Free;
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
  LIndex: Integer;
  LNewest: TDate;
  LNotFound: Integer;
  LSaved: Integer;
begin
  LFailures := 0;
  LNewest   := 0;
  LNotFound := 0;
  LSaved    := 0;
  try
    LDays  := OrderedDays;
    LIndex := 0;
    while (LIndex < Length(LDays)) and (LFailures < C_MAX_FAILURES) and (LNotFound < C_MAX_NOT_FOUND)
      and not Terminated do
    begin
      try
        if LoadDay(LDays[LIndex], LNewest) then
        begin
          Inc(LSaved);
          FFailedDays.Remove(LDays[LIndex]);
        end
        else if LNewest = 0 then
          Inc(LNotFound);
        LFailures := 0;
      except
        on E: Exception do
        begin
          Inc(LFailures);
          // Yeniden hata veren gün kuyruğun sonuna geçer: hep hata veren günler ötekilerin önünü kapatmaz.
          FFailedDays.Remove(LDays[LIndex]);
          FFailedDays.Add(LDays[LIndex]);
          LogOnce(FormatDateTime('yyyy-mm-dd', LDays[LIndex]), E);
        end;
      end;
      Inc(LIndex);
      // Siteyi yormamak için istekler arasında beklenir (servis dururken beklenmez).
      FStopEvent.WaitFor(C_PAUSE_MS);
    end;
    if LNotFound >= C_MAX_NOT_FOUND then
      raise EExchangeRateLoader.CreateFmt('tcmb.gov.tr answered HTTP %d for %d days in a row',
        [C_HTTP_NOT_FOUND, LNotFound]);
    if (LFailures = 0) and (FFailedDays.Count = 0) and (FLoggedErrors.Count > 0) and not Terminated then
    begin
      FLoggedErrors.Clear;
      TApiLog.Info('Exchange rates: loading works again.');
    end;
  except
    on E: Exception do
      LogOnce('the missing days', E);
  end;
  if LSaved > 0 then
    TApiLog.Info(Format('Exchange rates: %d day(s) loaded.', [LSaved]));
end;

procedure TExchangeRateLoader.LogOnce(const AWhat: string; AError: Exception);
var
  LText: string;
begin
  LText := AError.ClassName + ': ' + AError.Message;
  if FLoggedErrors.IndexOf(LText) < 0 then
  begin
    FLoggedErrors.Add(LText);
    TApiLog.Error(Format('Exchange rates: loading %s failed and will be tried again: %s', [AWhat, LText]));
  end;
end;

function TExchangeRateLoader.OrderedDays: TArray<TDate>;
var
  LDays: TList<TDate>;
  LIndex: Integer;
begin
  LDays := TList<TDate>.Create;
  try
    LDays.AddRange(MissingDays);
    LDays.Reverse;
    for LIndex := FFailedDays.Count - 1 downto 0 do
    begin
      // Artık eksik olmayan gün (elle yazılmış, alım kapatılmış) hatalı sayılmaz.
      if LDays.Remove(FFailedDays[LIndex]) < 0 then
        FFailedDays.Delete(LIndex);
    end;
    LDays.AddRange(FFailedDays);
    Result := LDays.ToArray;
  finally
    LDays.Free;
  end;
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

function TExchangeRateLoader.LoadDay(ADay: TDate; var ANewest: TDate): Boolean;
var
  LBulletin: string;
begin
  LBulletin := Download(ADay);
  Result    := (LBulletin <> '') or (ANewest > ADay);
  if Result then
  begin
    SaveDay(ADay, LBulletin);
    // Yazılabilen bülten, sitenin doğru yanıt verdiğini gösterir (200 dönen bir hata sayfasını yordam reddeder).
    if LBulletin = '' then
      TApiLog.Info(Format('Exchange rates: no bulletin was published on %s.', [FormatDateTime('yyyy-mm-dd', ADay)]))
    else if ADay > ANewest then
      ANewest := ADay;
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
        raise EExchangeRateLoader.Create('The bulletin is empty');
    end
    else if LResponse.StatusCode <> C_HTTP_NOT_FOUND then
      raise EExchangeRateLoader.CreateFmt('tcmb.gov.tr returned HTTP %d', [LResponse.StatusCode]);
  finally
    // Yanıt nesnesi istemciden önce bırakılır.
    LResponse := nil;
    LClient.Free;
  end;
end;

end.
