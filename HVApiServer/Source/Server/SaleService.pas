unit SaleService;

interface

uses
  System.Classes,
  XData.Service.Common,
  XData.Security.Attributes;

type
  /// Satış sorgusu: operatörün satabileceği odalar ve fiyatları. Sonuç servisin belleğinden hesaplanır (uSaleMemory);
  /// rezervasyon anında [contract].[GetStayOffers] ile yeniden denetlenmelidir. Yetki: Contracts formu, Read.
  ///
  ///   POST sales/search  -> {"items":[{...}],"total":n}
  ///        gövde: {"OperatorID":1125,"HotelIDs":[30961],"ArrivalDate":"2027-06-19","Nights":7,"Adult":2,
  ///                "ChildAges":[7]}; diğer alanlar uSaleJson'dadır. HotelIDs verilmezse bütün oteller aranır.
  ///        Konaklama uç uca gelen iki kontrata yayılıyorsa teklifte NextContractID, NextRevisionID, NextDate,
  ///        NextBoardID ve NextPaxID de vardır: NextDate gecesinden sonrası o kontratındır, tutarlar iki kontratın
  ///        toplamıdır. NextBoardID BoardID'den farklı olabilir.
  ///   GET  sales/status  -> belleğin durumu
  ///
  /// Hatalar: 400 istek geçersiz, 403 yetki yok, 501 saleMemoryEnabled kapalı, 503 ilk yükleme sürüyor.
  [ServiceContract]
  [Route('sales')]
  ISaleService = interface(IInvokable)
    ['{8E2F4B71-6C35-4D0A-A1B9-53C7E0D2946F}']
    [Authorize]
    [HttpPost, Route('search')]
    function Search(Body: TStream): TStream;
    [Authorize]
    [HttpGet, Route('status')]
    function GetStatus: TStream;
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(ISaleService));

end.
