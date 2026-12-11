unit TranslateService;

interface

uses
  XData.Service.Common,
  XData.Security.Attributes;

type
  TTranslateRequest = class
  strict private
    FText: string;
    FFromLanguage: string;
    FToLanguage: string;
  public
    property Text: string read FText write FText;
    property FromLanguage: string read FFromLanguage write FFromLanguage;
    property ToLanguage: string read FToLanguage write FToLanguage;
  end;

  /// Metin çevirisi. Yanıt çevrilmiş metindir ({"value": "..."}).
  /// Çeviri servisi yapılandırılmamışsa 501 döner.
  [ServiceContract]
  [Route('translate')]
  ITranslateService = interface(IInvokable)
    ['{C5C42511-D615-4931-90AE-0426C9C4D303}']
    [Authorize]
    [HttpPost, Route('')]
    function Translate([FromBody] ARequest: TTranslateRequest): string;
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(ITranslateService));

end.
