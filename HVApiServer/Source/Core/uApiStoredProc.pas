unit uApiStoredProc;

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  FireDAC.Stan.Param;

type
  EApiStoredProc = class(Exception);

  /// Saklı yordam çağrıları için ortak yardımcı. Delphi tarafında SQL metni tutulmaz: sorguların
  /// tamamı veritabanındaki yordamlardadır; parametre listesi (ad, tip, uzunluk) Prepare sırasında
  /// sunucudan okunur.
  /// İ1 (19.12.2026): parametre listesi yordam başına bellekte tutulur. İlk çağrıda sunucudan okunur; sonraki
  /// çağrılarda kopyalanır ve FireDAC'ın metadata sorgusu (fiMeta) atlanır. Kayıt C_CACHE_SECONDS sonra ya da
  /// istenen parametre bulunamadığında (yordam imzası değişmiş olabilir) düşer; ClearCache hepsini siler.
  TApiStoredProc = class
  public
    /// Yordamı hazırlar (parametreleri dolu döner). Çağıran, dönen nesneyi try..finally ile serbest bırakır.
    class function New(AConnection: TFDConnection; const ASchema: string; const AName: string): TFDStoredProc; static;
    /// AName '@' olmadan verilir. Parametre yoksa EApiStoredProc fırlatır: yordamın imzası
    /// değiştiğinde hata sessizce yutulmaz.
    class function Param(AProc: TFDStoredProc; const AName: string): TFDParam; static;
    /// Önbelleği boşaltır (ör. script uygulandıktan sonra servisi yeniden başlatmadan tazelemek için).
    class procedure ClearCache; static;
    /// Önbellekteki yordam sayısı (test ve izleme).
    class function CachedCount: Integer; static;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  FireDAC.Stan.Option;

const
  C_PARAM_PREFIX  = '@';   // SQL Server parametre adları
  C_CACHE_SECONDS = 300;   // imza değişikliği servis yeniden başlatılmadan en geç bu sürede görülür

type
  TCachedParams = class
  public
    Params: TFDParams;
    LoadedAt: UInt64;
    constructor Create;
    destructor Destroy; override;
  end;

var
  GCache: TObjectDictionary<string, TCachedParams>;
  GLock: TObject;

constructor TCachedParams.Create;
begin
  inherited Create;
  Params := TFDParams.Create;
end;

destructor TCachedParams.Destroy;
begin
  Params.Free;
  inherited Destroy;
end;

function CacheKey(const ASchema: string; const AName: string): string;
begin
  Result := LowerCase(ASchema + '.' + AName);
end;

// Önbellekte geçerli kayıt varsa parametreleri AProc'a kopyalar ve True döner.
function CopyFromCache(const AKey: string; AProc: TFDStoredProc): Boolean;
var
  LEntry: TCachedParams;
begin
  Result := False;
  TMonitor.Enter(GLock);
  try
    if not GCache.TryGetValue(AKey, LEntry) then
      Exit;
    if TThread.GetTickCount64 - LEntry.LoadedAt >= UInt64(C_CACHE_SECONDS) * 1000 then
    begin
      GCache.Remove(AKey);
      Exit;
    end;
    AProc.Params.Assign(LEntry.Params);
    Result := True;
  finally
    TMonitor.Exit(GLock);
  end;
end;

procedure StoreInCache(const AKey: string; AProc: TFDStoredProc);
var
  LEntry: TCachedParams;
  LIndex: Integer;
begin
  LEntry := TCachedParams.Create;
  try
    LEntry.Params.Assign(AProc.Params);
    for LIndex := 0 to LEntry.Params.Count - 1 do
      LEntry.Params[LIndex].Clear;
    LEntry.LoadedAt := TThread.GetTickCount64;
    TMonitor.Enter(GLock);
    try
      GCache.AddOrSetValue(AKey, LEntry);
      LEntry := nil;
    finally
      TMonitor.Exit(GLock);
    end;
  finally
    LEntry.Free;
  end;
end;

procedure DropFromCache(const AKey: string);
begin
  TMonitor.Enter(GLock);
  try
    GCache.Remove(AKey);
  finally
    TMonitor.Exit(GLock);
  end;
end;

class function TApiStoredProc.New(AConnection: TFDConnection; const ASchema: string;
  const AName: string): TFDStoredProc;
var
  LKey: string;
begin
  LKey   := CacheKey(ASchema, AName);
  Result := TFDStoredProc.Create(nil);
  try
    Result.Connection     := AConnection;
    Result.SchemaName     := ASchema;
    Result.StoredProcName := AName;
    if CopyFromCache(LKey, Result) then
    begin
      // Parametreler hazır: FireDAC yordam tanımını sunucudan yeniden okumaz.
      Result.FetchOptions.Items := Result.FetchOptions.Items - [fiMeta];
      Result.Prepare;
    end
    else
    begin
      Result.Prepare;
      StoreInCache(LKey, Result);
    end;
  except
    Result.Free;
    raise;
  end;
end;

class function TApiStoredProc.Param(AProc: TFDStoredProc; const AName: string): TFDParam;
begin
  Result := AProc.FindParam(C_PARAM_PREFIX + AName);
  if Result = nil then
    Result := AProc.FindParam(AName);
  if Result = nil then
  begin
    // İmza değişmiş olabilir: bir sonraki çağrı tanımı sunucudan yeniden okusun.
    DropFromCache(CacheKey(AProc.SchemaName, AProc.StoredProcName));
    raise EApiStoredProc.CreateFmt('Stored procedure %s.%s has no parameter %s',
      [AProc.SchemaName, AProc.StoredProcName, AName]);
  end;
end;

class procedure TApiStoredProc.ClearCache;
begin
  TMonitor.Enter(GLock);
  try
    GCache.Clear;
  finally
    TMonitor.Exit(GLock);
  end;
end;

class function TApiStoredProc.CachedCount: Integer;
begin
  TMonitor.Enter(GLock);
  try
    Result := GCache.Count;
  finally
    TMonitor.Exit(GLock);
  end;
end;

initialization
  GLock  := TObject.Create;
  GCache := TObjectDictionary<string, TCachedParams>.Create([doOwnsValues]);

finalization
  GCache.Free;
  GLock.Free;

end.
