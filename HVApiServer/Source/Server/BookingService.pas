unit BookingService;

interface

uses
  System.Classes,
  XData.Service.Common,
  XData.Security.Attributes;

type
  /// Rezervasyon uçları (Sql\130, Sql\131). Yetki form 10294'tedir ve yordamlarda denetlenir. Liste ve geçmiş genel
  /// uçlardadır: v1/entities/bookings/list (form 10292), v1/entities/bookingchanges/list.
  ///
  ///   GET  bookings/{Id}                 -> kart. Doğum tarihi, pasaport, telefon ve mail yoktur.
  ///   GET  bookings/{Id}/guests          -> misafirlerin bütün bilgileri; Update yetkisi ister, okuyan kaydedilir.
  ///   GET  bookings/{Id}/cancel-preview  -> bugün iptal edilse kesilecek ceza: {"penalties":[...]}
  ///   POST bookings                      -> yeni kayıt; gövde SaveBooking belgesidir (alanlar: Sql\130)
  ///   PUT  bookings/{Id}                 -> değişiklik; gövdede rowVersion zorunludur. Verilmeyen alan değişmez;
  ///                                        guests ve flights verilirse listenin tamamıdır.
  ///        yanıt: {"bookingID":n,"status":1,"rowVersion":n,"isExisting":false,"isRepeated":false,"rooms":[...]}
  ///        Yeni kayıtta requestID (istemcinin GUID'i) verilirse aynı numarayla yinelenen istek kayıt açmaz, ilk
  ///        kaydın sonucu döner ("isRepeated":true).
  ///   POST bookings/{Id}/cancel   {"rowVersion":n,"reasonID":n,"bookingRoomIDs":[n],"notes":"","penaltyNights":n}
  ///   POST bookings/{Id}/reopen   {"rowVersion":n,"reasonID":n,"bookingRoomIDs":[n],"notes":"","overrideReason":""}
  ///   POST bookings/{Id}/no-show  {"rowVersion":n,"bookingRoomID":n,"buyingNights":n,"sellingNights":n,...}
  ///   POST bookings/{Id}/lock, bookings/{Id}/unlock  {"rowVersion":n,"bookingRoomIDs":[n],"notes":""}
  ///        bookingRoomIDs verilmezse bütün odalar. Bu dört uçta tanınmayan alan 400'dür.
  ///
  /// Otel teyidi (Sql\134). İş listesi v1/entities/bookingconfirmations/list (form 10292), kartın geçmişi
  /// v1/entities/bookingroomconfirmations/list. sent ve answer yalnızca kaydeder, otele bir şey göndermez:
  ///   POST bookings/confirmations/sent         {"confirmationIDs":[n],"channelID":3}   2 portal, 3 elle (varsayılan)
  ///   POST bookings/confirmations/{Id}/answer  {"rowVersion":n,"isConfirmed":true,"confirmationNo":"","reason":""}
  ///        Ret için reason zorunludur. Oda istekten sonra değiştiyse 409.
  ///   POST bookings/confirmations/mail-again   {"confirmationIDs":[n]}   maili gönderilemeyen ya da sonucu bilinmeyen
  ///        istekler (Sql\135). Sıraya koyar, maili uBookingJobs gönderir. Gönderim kapalıysa 422.
  ///
  /// Hatalar: 400 istek geçersiz, 403 yetki yok, 404 kayıt yok, 409 kayıt başkası tarafından değiştirildi,
  /// 413 gövde 1 MB'tan büyük, 422 kural (yer yok, oda kilitli ya da muhasebeleşmiş, giriş kapalı).
  [ServiceContract]
  [Route('bookings')]
  IBookingService = interface(IInvokable)
    ['{5D0C6A1E-7B34-4E92-9F18-C2A6E47D3B05}']
    [Authorize]
    [HttpGet, Route('{Id}')]
    function GetBooking(Id: Integer; [FromQuery] Language: string): TStream;
    [Authorize]
    [HttpGet, Route('{Id}/guests')]
    function GetGuests(Id: Integer): TStream;
    [Authorize]
    [HttpGet, Route('{Id}/cancel-preview')]
    function GetCancelPreview(Id: Integer): TStream;
    [Authorize]
    [HttpPost, Route('')]
    function CreateBooking(Body: TStream): TStream;
    [Authorize]
    [HttpPut, Route('{Id}')]
    function UpdateBooking(Id: Integer; Body: TStream): TStream;
    [Authorize]
    [HttpPost, Route('{Id}/cancel')]
    function CancelBooking(Id: Integer; Body: TStream): TStream;
    [Authorize]
    [HttpPost, Route('{Id}/reopen')]
    function ReopenBooking(Id: Integer; Body: TStream): TStream;
    [Authorize]
    [HttpPost, Route('{Id}/no-show')]
    function SetNoShow(Id: Integer; Body: TStream): TStream;
    [Authorize]
    [HttpPost, Route('{Id}/lock')]
    function LockRooms(Id: Integer; Body: TStream): TStream;
    [Authorize]
    [HttpPost, Route('{Id}/unlock')]
    function UnlockRooms(Id: Integer; Body: TStream): TStream;
    [Authorize]
    [HttpPost, Route('confirmations/sent')]
    function SetConfirmationsSent(Body: TStream): TStream;
    [Authorize]
    [HttpPost, Route('confirmations/mail-again')]
    function MailConfirmationsAgain(Body: TStream): TStream;
    [Authorize]
    [HttpPost, Route('confirmations/{Id}/answer')]
    function SetConfirmationAnswer(Id: Integer; Body: TStream): TStream;
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(IBookingService));

end.
