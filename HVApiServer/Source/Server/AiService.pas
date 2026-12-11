unit AiService;

interface

uses
  System.Classes,
  XData.Service.Common,
  XData.Security.Attributes;

type
  TAiAskRequest = class
  strict private
    FQuestion: string;
    FLanguage: string;
  public
    property Question: string read FQuestion write FQuestion;
    /// Kullanıcının arayüz dili (EN, TR, ...). Geçersizse İngilizce sayılır.
    property Language: string read FLanguage write FLanguage;
  end;

  /// Genel yapay zekâ asistanı. Masaüstü, web ve mobil istemciler aynı ucu kullanır.
  /// Yanıt: {"answer":"..","refused":false,"truncated":false,"model":"..","tools":[..],
  ///         "usage":{"inputTokens":n,"outputTokens":n,"cacheReadTokens":n},"durationMs":n}
  /// Hatalar: 400 soru boş / çok uzun, 429 dakikalık soru sınırı, 501 asistan yapılandırılmamış,
  ///          502 sağlayıcı hatası, 503 sağlayıcı yoğun.
  [ServiceContract]
  [Route('ai')]
  IAiService = interface(IInvokable)
    ['{6E2B7C1A-4F3D-4B8E-9A51-2D7C0E9F4A63}']
    [Authorize]
    [HttpPost, Route('ask')]
    function Ask([FromBody] ARequest: TAiAskRequest): TStream;
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(IAiService));

end.
