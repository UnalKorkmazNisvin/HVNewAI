unit uAiRateLimiter;

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// Kullanıcı başına dakikalık istek sınırı (kayan pencere). Asistanın her sorusu birden çok model çağrısı
  /// yapabildiği için maliyeti ve kötüye kullanımı sınırlar. İstek thread'lerinden kilitli kullanılır.
  TAiRateLimiter = class
  strict private
    FHits: TDictionary<Integer, TArray<UInt64>>;
    FLimit: Integer;
    FLock: TObject;
    FWindowMs: UInt64;
  public
    constructor Create(ALimitPerWindow: Integer; AWindowMs: UInt64 = 60000);
    destructor Destroy; override;
    /// ANowMs: ms cinsinden monoton zaman (testte verilir). Sınır aşılmamışsa isteği sayar ve True döner.
    function TryAcquire(AUsersID: Integer; ANowMs: UInt64): Boolean; overload;
    function TryAcquire(AUsersID: Integer): Boolean; overload;
    property Limit: Integer read FLimit;
  end;

implementation

uses
  System.Classes;

constructor TAiRateLimiter.Create(ALimitPerWindow: Integer; AWindowMs: UInt64);
begin
  inherited Create;
  FLimit    := ALimitPerWindow;
  FWindowMs := AWindowMs;
  FLock     := TObject.Create;
  FHits     := TDictionary<Integer, TArray<UInt64>>.Create;
end;

destructor TAiRateLimiter.Destroy;
begin
  FHits.Free;
  FLock.Free;
  inherited Destroy;
end;

function TAiRateLimiter.TryAcquire(AUsersID: Integer): Boolean;
begin
  Result := TryAcquire(AUsersID, TThread.GetTickCount64);
end;

function TAiRateLimiter.TryAcquire(AUsersID: Integer; ANowMs: UInt64): Boolean;
var
  LHit: UInt64;
  LHits: TArray<UInt64>;
  LKept: TList<UInt64>;
begin
  if FLimit <= 0 then
    Exit(False);
  TMonitor.Enter(FLock);
  try
    if not FHits.TryGetValue(AUsersID, LHits) then
      LHits := nil;
    LKept := TList<UInt64>.Create;
    try
      // Pencerenin dışında kalan istekler atılır.
      for LHit in LHits do
      begin
        if ANowMs - LHit < FWindowMs then
          LKept.Add(LHit);
      end;
      Result := LKept.Count < FLimit;
      if Result then
        LKept.Add(ANowMs);
      if LKept.Count = 0 then
        FHits.Remove(AUsersID)
      else
        FHits.AddOrSetValue(AUsersID, LKept.ToArray);
    finally
      LKept.Free;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

end.
