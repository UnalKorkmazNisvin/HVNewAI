unit EntityV1Service;

interface

uses
  System.Classes,
  XData.Service.Common,
  XData.Security.Attributes;

type
  /// Entity uçlarının sürümlü (v1) sözleşmesi. Eski 'entities/*' uçları masaüstü için aynen kalır;
  /// web ve mobil istemciler bu uçları kullanır. Farklar:
  ///   - Gövde doğrudan JSON nesnesidir (Data alanında JSON metni yoktur, çift kodlama yapılmaz).
  ///   - Tablo adı ve kayıt no URL'dedir; HTTP fiili işlemi belirler.
  ///   - 'meta' uçları her tablonun parametrelerini, kolonlarını ve rollerini verir; istemci formunu
  ///     ve tipli modelini buradan üretir.
  ///
  ///   GET    v1/meta/entities                 -> {"entities":[{"name","schema","key",
  ///                                               "list","item","save","delete"}]}
  ///   GET    v1/meta/entities/{Name}          -> {"entity","schema","key","list":{...},"item":{...},"save":{...}}
  ///   GET    v1/meta/screens                  -> {"pages":[...],"screens":[...],"lookups":[...]} ekran tanımları
  ///                                               (Sql\072, uScreenDefsRepository)
  ///   POST   v1/entities/{Name}/list          gövde: süzgeç + Search/SortBy/Page/PageSize -> {"items":[...],"total":n}
  ///   GET    v1/entities/{Name}/{Id}?Language= -> {"item":{...}}   kayıt yoksa 404
  ///   POST   v1/entities/{Name}               gövde: alanlar -> {"value": <yeni kayıt no>}
  ///   PUT    v1/entities/{Name}/{Id}          gövde: alanlar (Version dahil) -> {"value": <kayıt no>}
  ///   DELETE v1/entities/{Name}/{Id}          kaydı silinmiş işaretler
  ///   GET    v1/entities/{Name}/{Id}/history?Language= -> {"items":[...],"total":n} kaydın değişiklik geçmişi
  ///                                               (Sql\078; kayıt okunamıyorsa 404)
  ///
  /// Parametre adları A öneki taşımaz: route yer tutucuları ve query parametreleri URL sözleşmesinin
  /// parçasıdır.
  [ServiceContract]
  [Route('v1')]
  IEntityV1Service = interface(IInvokable)
    ['{362FFEFB-9699-4988-9CE4-2A46FC1FC448}']
    [Authorize]
    [HttpGet, Route('meta/entities')]
    function GetEntities: TStream;
    [Authorize]
    [HttpGet, Route('meta/entities/{Name}')]
    function GetEntityMetadata(Name: string): TStream;
    [Authorize]
    [HttpGet, Route('meta/screens')]
    function GetScreens: TStream;
    [Authorize]
    [HttpPost, Route('entities/{Name}/list')]
    function ListItems(Name: string; Body: TStream): TStream;
    [Authorize]
    [HttpGet, Route('entities/{Name}/{Id}')]
    function GetItem(Name: string; Id: Integer; [FromQuery] Language: string): TStream;
    [Authorize]
    [HttpPost, Route('entities/{Name}')]
    function CreateItem(Name: string; Body: TStream): Integer;
    [Authorize]
    [HttpPut, Route('entities/{Name}/{Id}')]
    function UpdateItem(Name: string; Id: Integer; Body: TStream): Integer;
    [Authorize]
    [HttpDelete, Route('entities/{Name}/{Id}')]
    procedure DeleteItem(Name: string; Id: Integer);
    [Authorize]
    [HttpGet, Route('entities/{Name}/{Id}/history')]
    function GetHistory(Name: string; Id: Integer; [FromQuery] Language: string): TStream;
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(IEntityV1Service));

end.
