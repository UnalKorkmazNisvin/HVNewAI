unit HotelPortalService;

interface

uses
  System.Classes,
  XData.Service.Common,
  XData.Security.Attributes;

type
  /// Otel portalı (HVWeb\portal). Yalnızca otel kullanıcısına açıktır; personel 403 alır. Oteller her istekte
  /// token'daki kullanıcıdan bulunur (Sql\136); istemcinin gönderdiği hotelID yalnızca süzgeçtir. Başka otelin isteği 404'tür.
  /// Giriş auth/login'dir; gövdede "Portal": true gönderilir ve kullanıcı e-posta adresiyle bulunur.
  ///
  ///   GET  hotel/me?Language=TR          -> {"fullName":"","isOpen":true,"hotels":[{"hotelID":n,"hotelName":"",
  ///                                         "waiting":n,"overdue":n}]}
  ///   POST hotel/confirmations/list      {"view":"waiting","hotelID":0,"search":"","arrivalFrom":"2027-05-01",
  ///                                       "arrivalTo":null,"page":1,"pageSize":50,"language":"TR"}
  ///        view: waiting, answered, cancelled -> {"items":[...]}; toplam, her satırın totalCount alanındadır.
  ///        Liste POST'tur: aranan misafir adı adres satırına ve erişim loglarına yazılmasın.
  ///   GET  hotel/confirmations/{Id}?Language=TR  -> istek, "guests":[...], "flights":[...]
  ///   POST hotel/confirmations/answer    {"answers":[{"confirmationID":n,"rowVersion":n,"isConfirmed":true,
  ///                                       "confirmationNo":"","reason":""}]} -> {"answered":n}
  ///        Ret için reason zorunludur. En çok 200 cevap; biri bile yazılamıyorsa hiçbiri yazılmaz.
  ///
  /// Doğum tarihi, pasaport, telefon, mail ve fiyat hiçbir yanıtta yoktur.
  /// Hatalar: 400 istek geçersiz, 403 otel kullanıcısı değil, 404 istek yok, 409 rezervasyon ya da satır değişti,
  /// 413 gövde 1 MB'tan büyük, 422 teyitli istek reddedilemez ya da giriş kapalı.
  [ServiceContract]
  [Route('hotel')]
  IHotelPortalService = interface(IInvokable)
    ['{B7E2A9C4-3F61-4D0B-8A75-19C6D2E4F8A3}']
    [Authorize]
    [HttpGet, Route('me')]
    function GetCurrentUser([FromQuery] Language: string): TStream;
    [Authorize]
    [HttpPost, Route('confirmations/list')]
    function ListRequests(Body: TStream): TStream;
    [Authorize]
    [HttpGet, Route('confirmations/{Id}')]
    function GetRequest(Id: Integer; [FromQuery] Language: string): TStream;
    [Authorize]
    [HttpPost, Route('confirmations/answer')]
    function SetAnswers(Body: TStream): TStream;
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(IHotelPortalService));

end.
