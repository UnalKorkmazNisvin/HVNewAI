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
    FRealtimePort: Integer;
    FRealtimePath: string;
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
    /// Anlık bildirim (WebSocket) portu ve yolu; sunucu REST adresindeki sunucudur. Port 0 ise anlık bildirim
    /// kullanılmaz. Sunucudaki karşılığı settings.json -> realtimePort (varsayılan 2302).
    property RealtimePort: Integer read FRealtimePort write FRealtimePort;
    property RealtimePath: string read FRealtimePath write FRealtimePath;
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
  C_DEFAULT_REALTIME_PORT = 2302;
  C_DEFAULT_REALTIME_PATH = '/hv/realtime';

constructor TClientSettings.Create;
begin
  inherited Create;
  FBaseUrl      := C_DEFAULT_BASE_URL;
  FRealtimePort := C_DEFAULT_REALTIME_PORT;
  FRealtimePath := C_DEFAULT_REALTIME_PATH;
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
        FRealtimePort  := LJson.GetValue<Integer>('realtimePort', FRealtimePort);
        FRealtimePath  := LJson.GetValue<string>('realtimePath', FRealtimePath);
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
    LJson.AddPair('realtimePort', TJSONNumber.Create(FRealtimePort));
    LJson.AddPair('realtimePath', FRealtimePath);
    TFile.WriteAllText(FileName, LJson.Format(2), TEncoding.UTF8);
  finally
    LJson.Free;
  end;
end;

end.
