unit uSaleSearch;

interface

uses
  System.SysUtils,
  System.Classes;

type
  /// sales/search ve integration/search'ün ortak adımları
  TSaleSearch = class
  strict private
    class function ReadBody(ABody: TStream): string; static;
  public
    /// AOperatorID > 0: entegratör araması. Operatör anahtardan gelir; alış bilgisi yanıta yazılmaz.
    /// Hatalar: 400 istek geçersiz, 413 gövde büyük, 501 bellek kapalı, 503 ilk yükleme sürüyor.
    class function Execute(ABody: TStream; AOperatorID: Integer): TStream; static;
    /// JSON yanıtı; akışı XData serbest bırakır.
    class function ToStream(const ABytes: TBytes): TStream; static;
  end;

implementation

uses
  System.Generics.Collections,
  XData.Server.Module,
  XData.Sys.Exceptions,
  uSaleEngine,
  uSaleJson,
  uSaleMemory;

const
  C_CONTENT_TYPE = 'application/json; charset=utf-8';
  C_HTTP_BAD_REQUEST = 400;
  C_HTTP_NOT_IMPLEMENTED = 501;
  C_HTTP_TOO_LARGE = 413;
  C_HTTP_UNAVAILABLE = 503;
  C_MAX_BODY = 65536;

/// Akış XData'nındır; serbest bırakılmaz.
class function TSaleSearch.ReadBody(ABody: TStream): string;
var
  LBytes: TBytes;
  LCount: Integer;
  LRead: Integer;
begin
  LCount := 0;
  SetLength(LBytes, C_MAX_BODY + 1);
  if ABody <> nil then
    repeat
      LRead := ABody.Read(LBytes[LCount], Length(LBytes) - LCount);
      Inc(LCount, LRead);
    until (LRead <= 0) or (LCount > C_MAX_BODY);
  if LCount > C_MAX_BODY then
    raise EXDataHttpException.Create(C_HTTP_TOO_LARGE, 'The request body is larger than 64 KB');
  Result := TEncoding.UTF8.GetString(LBytes, 0, LCount);
end;

class function TSaleSearch.ToStream(const ABytes: TBytes): TStream;
begin
  Result := TBytesStream.Create(ABytes);
  TXDataOperationContext.Current.Response.Headers.SetValue('content-type', C_CONTENT_TYPE);
end;

class function TSaleSearch.Execute(ABody: TStream; AOperatorID: Integer): TStream;
var
  LHotels: TArray<TSaleHotel>;
  LHotelID: Integer;
  LIndex: Integer;
  LOffers: TList<TSaleOffer>;
  LRequest: TSaleRequest;
  LSnapshot: ISaleSnapshot;
begin
  if not TSaleMemory.IsEnabled then
    raise EXDataHttpException.Create(C_HTTP_NOT_IMPLEMENTED, 'The sale search is not enabled on the server');
  LSnapshot := TSaleMemory.CurrentSnapshot;
  if LSnapshot = nil then
    raise EXDataHttpException.Create(C_HTTP_UNAVAILABLE, 'The sale data is being loaded; try again shortly');
  try
    LRequest := TSaleJson.Parse(ReadBody(ABody), Trunc(Now), AOperatorID);
  except
    on E: ESaleRequest do
      raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, E.Message);
  end;

  LHotels := LSnapshot.Hotels;
  LOffers := TList<TSaleOffer>.Create;
  try
    if LRequest.HotelIDs = nil then
      for LIndex := 0 to High(LHotels) do
        TSaleEngine.SearchHotel(LHotels[LIndex], LRequest.Query, LOffers)
    else
      for LHotelID in LRequest.HotelIDs do
      begin
        LIndex := LSnapshot.HotelIndex(LHotelID);
        if LIndex >= 0 then
          TSaleEngine.SearchHotel(LHotels[LIndex], LRequest.Query, LOffers);
      end;
    Result := ToStream(TSaleJson.Write(LOffers, AOperatorID <= 0));
  finally
    LOffers.Free;
  end;
end;

end.
