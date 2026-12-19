unit HotelFileService;

interface

uses
  System.Classes,
  XData.Service.Common,
  XData.Security.Attributes;

type
  /// Otel dosyalarının kendisi (İ5, Sql\081). Dosya JSON'da Base64 olarak taşınmaz: gövde ve yanıt dosyanın
  /// kendisidir (application/octet-stream). Meta veri (liste, açıklama, sıra, silme) genel entity uçlarındadır
  /// (entities/* ya da v1/entities/hotelfiles). Yetki yordamlardadır (Hotels formu: Read 10444, Create 10443).
  ///
  ///   POST hotelfiles/upload?HotelID=..&FileName=..&FileDetail=..&FileOrder=..
  ///        gövde: dosya (en çok 10 MB) -> {"value": <FileID>}
  ///   GET  hotelfiles/{FileID}/content
  ///        yanıt: dosya; Content-Disposition dosya adını, X-HV-Sha256 SHA-256 özetini (hex) verir.
  ///
  /// Parametre adları A öneki taşımaz: route ve query parametreleri URL sözleşmesinin parçasıdır.
  [ServiceContract]
  [Route('hotelfiles')]
  IHotelFileService = interface(IInvokable)
    ['{6B3E6A52-2C1E-4F0B-9D5A-8E1F3C7A4B21}']
    [Authorize]
    [HttpPost, Route('upload')]
    function Upload([FromQuery] HotelID: Integer; [FromQuery] FileName: string; [FromQuery] FileDetail: string;
      [FromQuery] FileOrder: Integer; Body: TStream): Integer;
    [Authorize]
    [HttpGet, Route('{FileID}/content')]
    function GetContent(FileID: Integer): TStream;
  end;

implementation

initialization
  RegisterServiceType(TypeInfo(IHotelFileService));

end.
