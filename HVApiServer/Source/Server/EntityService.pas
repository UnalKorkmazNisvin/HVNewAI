unit EntityService;

interface

uses
  System.Classes,
  XData.Service.Common,
  XData.Security.Attributes;

type
  /// Entity uçlarının istek gövdesi.
  ///   Entity : tablo adı ('system', 'commons', 'geographics', 'financials', 'users', 'usersgrants')
  ///   Id     : kayıt numarası (item, delete; save'de 0 = yeni kayıt)
  ///   Data   : JSON metni. list'te süzgeçler, save'de kaydın alanları; alan adları yordamın
  ///            parametre adlarıdır (ör. {"Language":"TR","Type":1013}).
  ///            Sayfalı liste yordamlarında (ör. hotels, rooms) isteğe bağlı: "Search", "SortBy",
  ///            "Page" (1'den), "PageSize" (en çok 500). Gönderilmezse tüm kayıtlar döner.
  TEntityRequest = class
  strict private
    FEntity: string;
    FId: Integer;
    FData: string;
  public
    property Entity: string read FEntity write FEntity;
    property Id: Integer read FId write FId;
    property Data: string read FData write FData;
  end;

  /// Tanım tablolarının ortak uçları. Tabloya özel servis yazılmaz: her tablo [system] şemasındaki
  /// Get...List / Get...Item / Crud... yordamlarıyla tanımlıdır (bkz. uEntityRepository).
  /// Yetki ve iş kuralları yordamlardadır; kullanıcı ve terminal bilgisi istekten değil token'dan
  /// ve istek başlığından alınır.
  ///
  ///   POST entities/list    -> {"items":[{...}, ...],"total":n}   total: süzgeçlere uyan kayıt sayısı
  ///   POST entities/item    -> {"item":{...}}            kayıt yoksa 404
  ///   POST entities/save    -> {"value": <kayıt no>}     Id = 0 ise ekler, değilse günceller
  ///   POST entities/delete  -> kaydı silinmiş işaretler
  ///   POST entities/status  -> {"updated":n,"skipped":m}  çoklu seçimde toplu durum (Sql\082). Data:
  ///                            {"Ids":[12,15],"Status":0}; en çok 500 kayıt, Status 0 ya da 1. Desteklenmeyen
  ///                            tablo 400; kayıtlardan birinin formunda Update yetkisi yoksa hiçbiri değişmez (403).
  ///   POST entities/history -> {"items":[...],"total":n}  kaydın değişiklik geçmişi (Sql\078), en yenisi başta.
  ///                            Kayıt item ucuyla okunamıyorsa (yetki ya da silinmiş) 404. Satırlar: VersionNo,
  ///                            ChangedAt (UTC, "Z"), Action (Created | Updated | Deleted), ChangedBy,
  ///                            ChangedByName, ChangedTerminal, FieldName, OldValue, NewValue.
  ///
  /// Kullanıcı kaydında (Entity = 'users') Data içindeki "Password" alanı doluysa parola sunucuda
  /// hash'lenir ve kullanıcı ilk girişinde parolasını değiştirmek zorunda kalır.
  [ServiceContract]
  [Route('entities')]
  IEntityService = interface(IInvokable)
    ['{C3A9D7E4-5B21-4F6A-9E0C-7D14B8A62F35}']
    [Authorize]
    [HttpPost, Route('list')]
    function GetList([FromBody] ARequest: TEntityRequest): TStream;
    [Authorize]
    [HttpPost, Route('item')]
    function GetItem([FromBody] ARequest: TEntityRequest): TStream;
    [Authorize]
    [HttpPost, Route('save')]
    function Save([FromBody] ARequest: TEntityRequest): Integer;
    [Authorize]
    [HttpPost, Route('delete')]
    procedure Delete([FromBody] ARequest: TEntityRequest);
    [Authorize]
    [HttpPost, Route('status')]
    function SetStatus([FromBody] ARequest: TEntityRequest): TStream;
    [Authorize]
    [HttpPost, Route('history')]
    function GetHistory([FromBody] ARequest: TEntityRequest): TStream;
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(IEntityService));

end.
