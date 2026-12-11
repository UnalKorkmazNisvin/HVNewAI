unit HealthService;

interface

uses
  XData.Service.Common;

type
  THealthInfo = class
  strict private
    FStatus: string;
    FDatabase: string;
    FServerTimeUtc: TDateTime;
  public
    property Status: string read FStatus write FStatus;
    property Database: string read FDatabase write FDatabase;
    property ServerTimeUtc: TDateTime read FServerTimeUtc write FServerTimeUtc;
  end;

  /// Anonim durum ucu; yönetim uygulaması ve izleme araçları kullanır. Ayrıntı sızdırmaz.
  [ServiceContract]
  [Route('health')]
  IHealthService = interface(IInvokable)
    ['{A2C7D2B4-5B0E-4F6B-8B8E-0E3A4B6C9D12}']
    [HttpGet, Route('')]
    function GetHealth: THealthInfo;
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(IHealthService));

end.
