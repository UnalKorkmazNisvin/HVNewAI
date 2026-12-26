unit IntegrationService;

interface

uses
  System.Classes,
  XData.Service.Common;

type
  /// Entegratörlerin (dış sistemlerin) uçları. Token yerine operatöre özel API anahtarı ister (X-Api-Key; uApiKeys).
  /// Anahtar HVApiManager > API keys penceresinde üretilir.
  ///
  ///   POST integration/search  -> {"items":[{...}],"total":n}
  ///        gövde: {"HotelIDs":[30961],"ArrivalDate":"2027-06-19","Nights":7,"Adult":2,"ChildAges":[7]}
  ///        Operatör anahtarınkidir, satış günü bugündür. Yanıtta yalnızca satış fiyatı vardır.
  ///        Konaklama uç uca gelen iki kontrata yayılıyorsa teklifte NextContractID, NextRevisionID, NextDate,
  ///        NextBoardID ve NextPaxID de vardır: NextDate gecesinden sonrası o kontratındır, tutarlar iki kontratın
  ///        toplamıdır. NextBoardID BoardID'den farklı olabilir.
  ///
  /// Hatalar: 400 istek geçersiz, 401 anahtar yok ya da geçersiz, 429 anahtarın dakikalık sınırı aşıldı,
  /// 501 saleMemoryEnabled kapalı, 503 ilk yükleme sürüyor.
  [ServiceContract]
  [Route('integration')]
  IIntegrationService = interface(IInvokable)
    ['{3B7D0E52-94C1-4F68-8A2D-1E6F5C0B7A93}']
    [HttpPost, Route('search')]
    function Search(Body: TStream): TStream;
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(IIntegrationService));

end.
