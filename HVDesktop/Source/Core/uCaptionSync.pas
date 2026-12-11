unit uCaptionSync;

interface

uses
  uApiClient;

type
  /// Kullanıcının dili için caption setini sunucudan alır ve TLocalizer'a yükler.
  /// Set %AppData%\HappyVerse\Desktop\captions-<DİL>.json dosyasında saklanır; sunucuya eldeki sürüm
  /// gönderilir ve değişmediyse içerik yeniden indirilmez. Sunucuya ulaşılamazsa saklanan set kullanılır.
  TCaptionSync = class
  strict private
    class function CacheFileName(const ALanguage: string): string; static;
    class function ReadCache(const AFileName: string; out AVersion: string): string; static;
    class function IsUnchanged(const AResponse: string): Boolean; static;
  public
    /// Setin nereden geldiğini anlatan kısa bir özet döndürür (log için).
    class function Run(AClient: THVApiClient; const ALanguage: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  System.JSON,
  uClientLog,
  uClientPaths,
  uLocalizer;

const
  C_SET_FORMAT     = 2;
  C_SOURCE_SERVER  = 'server';
  C_SOURCE_CACHE   = 'cache (up to date)';
  C_SOURCE_OFFLINE = 'cache (server unreachable)';

class function TCaptionSync.CacheFileName(const ALanguage: string): string;
var
  LChar: Char;
  LSafe: string;
begin
  LSafe := '';
  for LChar in UpperCase(ALanguage) do
  begin
    if CharInSet(LChar, ['A' .. 'Z']) then
      LSafe := LSafe + LChar;
  end;
  Result := ClientDataFolder + 'captions-' + LSafe + '.json';
end;

class function TCaptionSync.ReadCache(const AFileName: string; out AVersion: string): string;
var
  LJson: TJSONValue;
begin
  Result   := '';
  AVersion := '';
  if not FileExists(AFileName) then
    Exit;
  try
    Result := TFile.ReadAllText(AFileName, TEncoding.UTF8);
    LJson  := TJSONObject.ParseJSONValue(Result);
    try
      // Eski biçimli kopya geçersiz sayılır ve set yeniden indirilir.
      if (LJson is TJSONObject) and (LJson.GetValue<Integer>('format', 0) = C_SET_FORMAT) then
        AVersion := LJson.GetValue<string>('version', '');
    finally
      LJson.Free;
    end;
  except
    on E: Exception do
    begin
      TClientLog.Error('Caption cache could not be read: ' + E.Message);
      Result := '';
    end;
  end;
  // Sürümü okunamayan dosya geçersiz sayılır ve set yeniden indirilir.
  if AVersion = '' then
    Result := '';
end;

class function TCaptionSync.IsUnchanged(const AResponse: string): Boolean;
var
  LJson: TJSONValue;
begin
  LJson := TJSONObject.ParseJSONValue(AResponse);
  try
    Result := (LJson is TJSONObject) and LJson.GetValue<Boolean>('unchanged', False);
  finally
    LJson.Free;
  end;
end;

class function TCaptionSync.Run(AClient: THVApiClient; const ALanguage: string): string;
var
  LCached: string;
  LCachedVersion: string;
  LFileName: string;
  LResponse: string;
  LSet: string;
  LSource: string;
begin
  LFileName := CacheFileName(ALanguage);
  LCached   := ReadCache(LFileName, LCachedVersion);
  try
    LResponse := AClient.GetCaptions(ALanguage, LCachedVersion);
    if (LCached <> '') and IsUnchanged(LResponse) then
    begin
      LSet    := LCached;
      LSource := C_SOURCE_CACHE;
    end
    else
    begin
      LSet    := LResponse;
      LSource := C_SOURCE_SERVER;
      TFile.WriteAllText(LFileName, LResponse, TEncoding.UTF8);
    end;
  except
    on E: EApiError do
    begin
      // Sunucu yanıt vermiyorsa eldeki set kullanılır; o da yoksa hata çağırana iletilir.
      if LCached = '' then
        raise;
      TClientLog.Error('Captions could not be fetched, using cache: ' + E.Message);
      LSet    := LCached;
      LSource := C_SOURCE_OFFLINE;
    end;
  end;
  TLocalizer.LoadCaptionSet(LSet);
  Result := Format('Captions (%s): %d captions, %d messages, version %s, source: %s',
    [UpperCase(ALanguage), TLocalizer.CaptionCount, TLocalizer.MessageCount, TLocalizer.CaptionVersion, LSource]);
  TClientLog.Info(Result);
end;

end.
