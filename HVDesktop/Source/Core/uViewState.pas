unit uViewState;

interface

uses
  System.SysUtils;

type
  /// Bir listenin ya da sayfanın içerik durumu (İ11). Ortak durum paneli (TStatePanel) bu duruma göre metin,
  /// simge ve "Try again" düğmesini gösterir.
  ///  vsData     kayıt var, panel gizli
  ///  vsLoading  istek sürüyor
  ///  vsEmpty    sunucu hiç kayıt döndürmedi
  ///  vsNoMatch  kayıt var ama arama metnine uyan yok
  ///  vsNoAccess yetki yok ya da oturum düştü (HTTP 401 / 403)
  ///  vsOffline  sunucuya ulaşılamadı (EApiError.StatusCode = 0)
  ///  vsError    diğer hatalar
  TViewState = (vsData, vsLoading, vsEmpty, vsNoMatch, vsNoAccess, vsOffline, vsError);

  TViewStates = class
  public
    class function OfStatusCode(AStatusCode: Integer): TViewState; static;
    /// Arka plandaki istekte yakalanan hata; EApiError değilse vsError.
    class function OfException(AError: Exception): TViewState; static;
    /// ATotal sunucudan gelen, AVisible arama süzgecinden geçen kayıt sayısıdır.
    class function OfRows(ATotal: Integer; AVisible: Integer): TViewState; static;
    /// Yeniden denemenin anlamlı olduğu durumlar (bağlantı ve sunucu hataları).
    class function CanRetry(AState: TViewState): Boolean; static;
  end;

implementation

uses
  uApiClient;

const
  C_HTTP_NO_RESPONSE  = 0;
  C_HTTP_UNAUTHORIZED = 401;
  C_HTTP_FORBIDDEN    = 403;

class function TViewStates.OfStatusCode(AStatusCode: Integer): TViewState;
begin
  case AStatusCode of
    C_HTTP_NO_RESPONSE:
      Result := vsOffline;
    C_HTTP_UNAUTHORIZED, C_HTTP_FORBIDDEN:
      Result := vsNoAccess;
  else
    Result := vsError;
  end;
end;

class function TViewStates.OfException(AError: Exception): TViewState;
begin
  if AError is EApiError then
    Result := OfStatusCode(EApiError(AError).StatusCode)
  else
    Result := vsError;
end;

class function TViewStates.OfRows(ATotal: Integer; AVisible: Integer): TViewState;
begin
  if ATotal <= 0 then
    Result := vsEmpty
  else if AVisible <= 0 then
    Result := vsNoMatch
  else
    Result := vsData;
end;

class function TViewStates.CanRetry(AState: TViewState): Boolean;
begin
  Result := AState in [vsOffline, vsError];
end;

end.
