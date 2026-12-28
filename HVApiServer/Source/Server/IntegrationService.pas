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
  ///   POST integration/bookings                      -> yeni rezervasyon; gövde BookingService'teki belgedir. Aynı
  ///        voucher ikinci kez gelirse kayıt açılmaz, ilk kaydın sonucu döner ("isExisting":true): yanıtı alamayan
  ///        entegratör isteği güvenle yineler. Voucher vermeyen aynı güvenceyi requestID (GUID) ile alır. Yer yoksa
  ///        rezervasyon istek (status 2) olarak yazılır.
  ///   GET  integration/bookings/{Id}                 -> kart (alış, kilit ve kullanıcı bilgisi yoktur)
  ///   PUT  integration/bookings/{Id}                 -> değişiklik; gövdede rowVersion zorunludur
  ///   GET  integration/bookings/{Id}/cancel-preview  -> bugün iptal edilse kesilecek ceza
  ///   POST integration/bookings/{Id}/cancel          -> {"rowVersion":n,"bookingRoomIDs":[n],"notes":""}
  ///        Anahtar yalnızca kendi operatörünün rezervasyonunu görür; başkasınınki 404'tür. Fiyat verilemez.
  ///
  /// Hatalar: 400 istek geçersiz, 401 anahtar yok ya da geçersiz, 404 rezervasyon yok, 409 rezervasyon değişti,
  /// 413 gövde büyük, 422 kural (yer yok, oda kilitli, giriş kapalı), 429 anahtarın dakikalık sınırı aşıldı,
  /// 501 saleMemoryEnabled kapalı, 503 ilk yükleme sürüyor. Anahtar listesini satış belleği yükler: saleMemoryEnabled
  /// kapalıyken bütün uçlar 401 döner.
  [ServiceContract]
  [Route('integration')]
  IIntegrationService = interface(IInvokable)
    ['{3B7D0E52-94C1-4F68-8A2D-1E6F5C0B7A93}']
    [HttpPost, Route('search')]
    function Search(Body: TStream): TStream;
    [HttpPost, Route('bookings')]
    function CreateBooking(Body: TStream): TStream;
    [HttpGet, Route('bookings/{Id}')]
    function GetBooking(Id: Integer; [FromQuery] Language: string): TStream;
    [HttpPut, Route('bookings/{Id}')]
    function UpdateBooking(Id: Integer; Body: TStream): TStream;
    [HttpGet, Route('bookings/{Id}/cancel-preview')]
    function GetCancelPreview(Id: Integer): TStream;
    [HttpPost, Route('bookings/{Id}/cancel')]
    function CancelBooking(Id: Integer; Body: TStream): TStream;
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(IIntegrationService));

end.
