unit CaptionService;

interface

uses
  System.Classes,
  XData.Service.Common,
  XData.Security.Attributes;

type
  /// Bir caption kaydının tüm alanları. Ekleme ve güncellemede istek gövdesi, tek kayıt okumada yanıttır.
  TCaptionUpdateRequest = class
  strict private
    FCaptionID: Integer;
    FCaptionType: Integer;
    FLanguage: string;
    FNameEN: string;
    FNameTR: string;
    FHintTR: string;
    FNameUser: string;
    FHintEN: string;
    FHintUser: string;
    FIconID: Integer;
    FLevel: Integer;
    FCaptionCode: string;
    FGroup: Integer;
    FLines: Integer;
    FOrder: Integer;
    FTruvaID: Integer;
    FReferenceID: Integer;
    FLabelSets: string;
    FNamesJson: string;
    FHintsJson: string;
    FGroupCode: string;
    FCategory: Integer;
    FStatus: Integer;
    FIsGroup: Boolean;
    FIsDefault: Boolean;
    FIsSpecial: Boolean;
    FUserID: Integer;
    FUserTerminal: string;
  public
    /// Güncelleme ve silmede zorunlu; yeni kayıtta kullanılmaz.
    property CaptionID: Integer read FCaptionID write FCaptionID;
    /// Yalnızca yeni kayıtta kullanılır: 1003 (caption) ya da 1005 (sistem mesajı).
    property CaptionType: Integer read FCaptionType write FCaptionType;
    /// NameUser ve HintUser alanlarının dili. EN ya da TR ise bu iki alan kullanılmaz;
    /// İngilizce ve Türkçe metinler her zaman NameEN/HintEN ve NameTR/HintTR alanlarındadır.
    property Language: string read FLanguage write FLanguage;
    property NameEN: string read FNameEN write FNameEN;
    property NameTR: string read FNameTR write FNameTR;
    property HintTR: string read FHintTR write FHintTR;
    property NameUser: string read FNameUser write FNameUser;
    property HintEN: string read FHintEN write FHintEN;
    property HintUser: string read FHintUser write FHintUser;
    property IconID: Integer read FIconID write FIconID;
    property Level: Integer read FLevel write FLevel;
    /// Yalnızca okumada dolar; sunucu üretir (CAP<no> ya da MSG<no>).
    property CaptionCode: string read FCaptionCode write FCaptionCode;
    property Group: Integer read FGroup write FGroup;
    property Lines: Integer read FLines write FLines;
    property Order: Integer read FOrder write FOrder;
    property TruvaID: Integer read FTruvaID write FTruvaID;
    property ReferenceID: Integer read FReferenceID write FReferenceID;
    /// Caption'ın girdiği seçim listelerinin adları, virgülle ayrılmış. Sistem mesajlarında kullanılmaz.
    property LabelSets: string read FLabelSets write FLabelSets;
    /// Tüm dillerin metinleri (dil detayları formu). Okumada kayıttaki JSON: {"names":[{"code","name"}]};
    /// yazmada değişen diller: [{"code":"DE","name":".."}]. Yazmada boşsa diğer dillere dokunulmaz.
    property NamesJson: string read FNamesJson write FNamesJson;
    property HintsJson: string read FHintsJson write FHintsJson;
    property GroupCode: string read FGroupCode write FGroupCode;
    property Category: Integer read FCategory write FCategory;
    property Status: Integer read FStatus write FStatus;
    property IsGroup: Boolean read FIsGroup write FIsGroup;
    property IsDefault: Boolean read FIsDefault write FIsDefault;
    property IsSpecial: Boolean read FIsSpecial write FIsSpecial;
    property UserID: Integer read FUserID write FUserID;
    property UserTerminal: string read FUserTerminal write FUserTerminal;
  end;

  /// Arayüz metinleri ([system].[Captions]). İstemci girişten sonra kullanıcının dili için bir kez çağırır
  /// ve sonucu yerelde saklar; sonraki çağrılarda elindeki sürümü gönderir.
  ///
  /// Yanıt (application/json):
  ///   {"language":"TR","version":"...","format":2,
  ///    "items":[[CaptionID, CaptionType, IconID, Level, "NameEN", "NameUser", "HintEN", "HintUser"], ...]}
  ///   CaptionType 1003: caption ve label metinleri, 1005: sistem mesajları.
  ///   İngilizce metin her zaman gelir; kullanıcı dilindeki metin İngilizcesiyle aynıysa boştur.
  ///   Sürüm değişmediyse: {"language":"TR","version":"...","format":2,"unchanged":true}
  ///
  /// Parametre adları sorgu dizesindeki adlardır (?Language=TR&Version=...), bu yüzden öneksiz bırakıldı.
  [ServiceContract]
  [Route('captions')]
  ICaptionService = interface(IInvokable)
    ['{1DF42E87-2736-420F-A903-31B57AD5EE2D}']
    [Authorize]
    [HttpGet, Route('')]
    function GetCaptions(Language: string; Version: string): TStream;
    /// Tek kaydı tüm alanlarıyla döndürür (giriş formu için): GET captions/item?CaptionID=..&Language=..
    [Authorize]
    [HttpGet, Route('item')]
    function GetCaption(CaptionID: Integer; Language: string): TCaptionUpdateRequest;
    /// Bir kaydın İngilizce ve verilen dildeki metinlerini ve diğer alanlarını günceller.
    [Authorize]
    [HttpPost, Route('update')]
    procedure UpdateCaption([FromBody] ARequest: TCaptionUpdateRequest);
    /// Yeni kayıt ekler; yanıt yeni CaptionID değeridir ({"value": 23901}).
    [Authorize]
    [HttpPost, Route('create')]
    function CreateCaption([FromBody] ARequest: TCaptionUpdateRequest): Integer;
    /// Kaydı pasife alır. Gövdede yalnızca CaptionID yeterlidir.
    [Authorize]
    [HttpPost, Route('delete')]
    procedure DeleteCaption([FromBody] ARequest: TCaptionUpdateRequest);
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(ICaptionService));

end.
