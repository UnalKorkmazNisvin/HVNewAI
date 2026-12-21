unit uMobileSettings;

// Mobil ayarlar (settings.json, uygulamanın özel klasöründe): sunucu adresi ve son kullanıcı adı.

interface

type
  TMobileSettings = class
  strict private
    FBaseUrl: string;
    FLastUserName: string;
    procedure SetBaseUrl(const AValue: string);
  public
    constructor Create;
    /// Platforma göre varsayılan adres. Android öykünücüsünde bilgisayarın localhost'u 10.0.2.2'dir;
    /// gerçek cihazda sunucunun ağ adresi (ör. http://192.168.1.20:2301/hv/api/) ayarlardan girilir.
    class function DefaultBaseUrl: string; static;
    procedure Load;
    procedure Save;
    property BaseUrl: string read FBaseUrl write SetBaseUrl;
    property LastUserName: string read FLastUserName write FLastUserName;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  uJsonHelper,
  uMobileLog,
  uMobilePaths;

const
  C_KEY_BASE_URL       = 'baseUrl';
  C_KEY_LAST_USER_NAME = 'lastUserName';

constructor TMobileSettings.Create;
begin
  inherited Create;
  FBaseUrl := DefaultBaseUrl;
end;

class function TMobileSettings.DefaultBaseUrl: string;
begin
  {$IFDEF ANDROID}
  Result := 'http://10.0.2.2:2301/hv/api/';
  {$ELSE}
  Result := 'http://127.0.0.1:2301/hv/api/';
  {$ENDIF}
end;

procedure TMobileSettings.SetBaseUrl(const AValue: string);
begin
  FBaseUrl := Trim(AValue);
  if (FBaseUrl <> '') and not FBaseUrl.EndsWith('/') then
    FBaseUrl := FBaseUrl + '/';
end;

procedure TMobileSettings.Load;
var
  LFile: string;
  LJson: TJSONValue;
begin
  LFile := TMobilePaths.SettingsFile;
  if not TFile.Exists(LFile) then
    Exit;
  LJson := TJSONObject.ParseJSONValue(TFile.ReadAllText(LFile, TEncoding.UTF8));
  try
    if LJson is TJSONObject then
    begin
      if TJsonHelper.Str(TJSONObject(LJson), C_KEY_BASE_URL) <> '' then
        BaseUrl := TJsonHelper.Str(TJSONObject(LJson), C_KEY_BASE_URL);
      FLastUserName := TJsonHelper.Str(TJSONObject(LJson), C_KEY_LAST_USER_NAME);
    end
    else
      TMobileLog.Warn('Settings file is not valid JSON; defaults are used.');
  finally
    LJson.Free;
  end;
end;

procedure TMobileSettings.Save;
var
  LJson: TJSONObject;
begin
  LJson := TJSONObject.Create;
  try
    LJson.AddPair(C_KEY_BASE_URL, FBaseUrl);
    LJson.AddPair(C_KEY_LAST_USER_NAME, FLastUserName);
    TFile.WriteAllText(TMobilePaths.SettingsFile, LJson.Format(2), TEncoding.UTF8);
  finally
    LJson.Free;
  end;
end;

end.
