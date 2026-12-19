unit uClientSettings;

interface

type
  /// İstemci ayarları: %AppData%\HappyVerse\Desktop\client.json. Gizli değer içermez.
  TClientSettings = class
  strict private
    FBaseUrl: string;
    FLastUserName: string;
    FRemember: Boolean;
    FAutoTranslate: Boolean;
    FRealtimeEnabled: Boolean;
    class function FileName: string; static;
  public
    constructor Create;
    procedure Load;
    procedure Save;
    property BaseUrl: string read FBaseUrl write FBaseUrl;
    property LastUserName: string read FLastUserName write FLastUserName;
    property Remember: Boolean read FRemember write FRemember;
    /// Giriş formlarında İngilizce metin girilince diğer dillere otomatik çeviri.
    property AutoTranslate: Boolean read FAutoTranslate write FAutoTranslate;
    /// Anlık bildirim (WebSocket). Adres REST adresinden türer: aynı sunucu ve port, yol <BaseUrl>realtime/ws.
    /// False ise bağlanılmaz. Eski client.json'daki realtimePort = 0 da kapalı sayılır.
    property RealtimeEnabled: Boolean read FRealtimeEnabled write FRealtimeEnabled;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  System.IOUtils,
  uClientLog,
  uClientPaths;

const
  C_FILE_NAME        = 'client.json';
  C_DEFAULT_BASE_URL = 'http://localhost:2301/hv/api/';
  C_KEY_REALTIME_ENABLED  = 'realtimeEnabled';
  // Eski ayar (ayrı port); yalnızca okunur: 0 ise anlık bildirim kapalıydı.
  C_KEY_REALTIME_PORT_OLD = 'realtimePort';

constructor TClientSettings.Create;
begin
  inherited Create;
  FBaseUrl      := C_DEFAULT_BASE_URL;
  FRealtimeEnabled := True;
end;

class function TClientSettings.FileName: string;
begin
  Result := ClientDataFolder + C_FILE_NAME;
end;

procedure TClientSettings.Load;
var
  LJson: TJSONValue;
begin
  if not FileExists(FileName) then
    Exit;
  try
    LJson := TJSONObject.ParseJSONValue(TFile.ReadAllText(FileName, TEncoding.UTF8));
    try
      if LJson is TJSONObject then
      begin
        FBaseUrl      := LJson.GetValue<string>('baseUrl', FBaseUrl);
        FLastUserName := LJson.GetValue<string>('lastUserName', FLastUserName);
        FRemember     := LJson.GetValue<Boolean>('remember', FRemember);
        FAutoTranslate := LJson.GetValue<Boolean>('autoTranslate', FAutoTranslate);
        if TJSONObject(LJson).GetValue(C_KEY_REALTIME_ENABLED) <> nil then
          FRealtimeEnabled := LJson.GetValue<Boolean>(C_KEY_REALTIME_ENABLED, FRealtimeEnabled)
        else
          FRealtimeEnabled := LJson.GetValue<Integer>(C_KEY_REALTIME_PORT_OLD, 1) > 0;
      end;
    finally
      LJson.Free;
    end;
  except
    on E: Exception do
      // Bozuk ayar dosyası uygulamayı durdurmaz; varsayılanlarla devam edilir.
      TClientLog.Error('Settings file could not be read: ' + E.Message);
  end;
end;

procedure TClientSettings.Save;
var
  LJson: TJSONObject;
begin
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('baseUrl', FBaseUrl);
    LJson.AddPair('lastUserName', FLastUserName);
    LJson.AddPair('remember', TJSONBool.Create(FRemember));
    LJson.AddPair('autoTranslate', TJSONBool.Create(FAutoTranslate));
    LJson.AddPair(C_KEY_REALTIME_ENABLED, TJSONBool.Create(FRealtimeEnabled));
    TFile.WriteAllText(FileName, LJson.Format(2), TEncoding.UTF8);
  finally
    LJson.Free;
  end;
end;

end.
