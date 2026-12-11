unit uAppContext;

interface

uses
  uApiClient,
  uClientSettings;

type
  /// Uygulama ömrü boyunca yaşayan paylaşılan nesneler.
  TAppContext = class
  strict private
    class var FClient: THVApiClient;
    class var FSettings: TClientSettings;
  public
    class procedure Initialize; static;
    class procedure Finalize; static;
    /// Bu makinenin adı; oturum açılırken okunur. Oturum açılmadan önce boştur.
    class function TerminalName: string; static;
    class property Client: THVApiClient read FClient;
    class property Settings: TClientSettings read FSettings;
  end;

implementation

uses
  System.SysUtils;

class procedure TAppContext.Initialize;
begin
  FSettings := TClientSettings.Create;
  FSettings.Load;
  FClient := THVApiClient.Create(FSettings.BaseUrl);
end;

class function TAppContext.TerminalName: string;
begin
  if FClient = nil then
    Result := ''
  else
    Result := FClient.TerminalName;
end;

class procedure TAppContext.Finalize;
begin
  FreeAndNil(FClient);
  FreeAndNil(FSettings);
end;

end.
