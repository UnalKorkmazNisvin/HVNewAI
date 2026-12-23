unit FactsheetService;

interface

uses
  XData.Service.Common,
  XData.Security.Attributes;

type
  /// Factsheet belgesinin yapay zekâ ile okunması (Sql\092). Öneri listesi, satırları, ekleme ve vazgeçme genel
  /// entity uçlarındadır (hotelfactsheetproposals, hotelfactsheetproposalrows).
  ///
  ///   POST factsheets/{FactsheetID}/extract?FileID=..   -> {"value": <ProposalID>}
  ///
  /// Okuma arka planda sürer; istemci hotelfactsheetproposals listesini durum değişene kadar aralıklarla okur.
  /// Hatalar: 400 dosya bağlı değil ya da PDF değil, 403 yetki, 404 factsheet yok, 409 süren okuma ya da bekleyen
  /// öneri var, 422 taslak değil, 429 sunucu başka belgeler okuyor, 501 yapay zekâ yapılandırılmamış.
  /// Parametre adları A öneki taşımaz: route ve query parametreleri URL sözleşmesinin parçasıdır.
  [ServiceContract]
  [Route('factsheets')]
  IFactsheetService = interface(IInvokable)
    ['{3D0C7E15-9A48-4C62-B7F1-5E2A96D8B34C}']
    [Authorize]
    [HttpPost, Route('{FactsheetID}/extract')]
    function Extract(FactsheetID: Integer; [FromQuery] FileID: Integer): Integer;
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(IFactsheetService));

end.
