unit uHotelPortalRepository;

interface

uses
  System.Classes,
  uBookingRepository;

type
  /// hotel/... uçlarının işi. Kullanıcı yalnızca token'dan alınır; otelini ve yetkisini yordamlar bulur (Sql\136).
  THotelPortalRepository = class
  strict private
    class function Caller: TBookingCaller; static;
    class function LanguageCode(const ALanguage: string): string; static;
  public
    class function CurrentUser(const ALanguage: string): TStream; static;
    class function List(ABody: TStream): TStream; static;
    class function Request(AConfirmationID: Integer; const ALanguage: string): TStream; static;
    class function Answer(ABody: TStream): TStream; static;
  end;

implementation

uses
  System.JSON,
  XData.Server.Module,
  XData.Sys.Exceptions;

const
  C_HTTP_BAD_REQUEST = 400;
  C_MAX_TERMINAL     = 60;
  C_MAX_LANGUAGE     = 3;
  C_DEFAULT_LANGUAGE = 'EN';
  C_TERMINAL_PREFIX  = 'PORTAL ';
  C_PROC_USER        = 'GetPortalUser';
  C_PROC_LIST        = 'GetPortalRequestsList';
  C_PROC_REQUEST     = 'GetPortalRequest';
  C_PROC_ANSWERS     = 'SetPortalRequestAnswers';
  C_JSON_ANSWERS     = 'answers';
  C_JSON_CONFIRM_ID  = 'confirmationID';
  C_JSON_LANGUAGE    = 'language';

// Kaydın izinde portal görünsün: "PORTAL 10.0.0.5". İstemcinin gönderdiği makine adına bakılmaz.
class function THotelPortalRepository.Caller: TBookingCaller;
begin
  Result          := TBookingCaller.FromToken;
  Result.Terminal := Copy(C_TERMINAL_PREFIX + TXDataOperationContext.Current.Request.RemoteIp, 1, C_MAX_TERMINAL);
end;

class function THotelPortalRepository.LanguageCode(const ALanguage: string): string;
begin
  Result := Copy(ALanguage, 1, C_MAX_LANGUAGE);
  if Result = '' then
    Result := C_DEFAULT_LANGUAGE;
end;

class function THotelPortalRepository.CurrentUser(const ALanguage: string): TStream;
var
  LBody: TJSONObject;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair(C_JSON_LANGUAGE, LanguageCode(ALanguage));
    Result := TBookingRepository.Execute(C_PROC_USER, Caller, LBody, ['', 'hotels']);
  finally
    LBody.Free;
  end;
end;

class function THotelPortalRepository.List(ABody: TStream): TStream;
var
  LBody: TJSONObject;
begin
  LBody := TBookingRepository.ReadRequest(ABody, ['view', 'hotelID', 'search', 'arrivalFrom', 'arrivalTo', 'page',
    'pageSize', C_JSON_LANGUAGE]);
  try
    Result := TBookingRepository.Execute(C_PROC_LIST, Caller, LBody, ['items']);
  finally
    LBody.Free;
  end;
end;

class function THotelPortalRepository.Request(AConfirmationID: Integer; const ALanguage: string): TStream;
var
  LBody: TJSONObject;
begin
  LBody := TJSONObject.Create;
  try
    LBody.AddPair(C_JSON_CONFIRM_ID, TJSONNumber.Create(AConfirmationID));
    LBody.AddPair(C_JSON_LANGUAGE, LanguageCode(ALanguage));
    Result := TBookingRepository.Execute(C_PROC_REQUEST, Caller, LBody, ['', 'guests', 'flights']);
  finally
    LBody.Free;
  end;
end;

class function THotelPortalRepository.Answer(ABody: TStream): TStream;
var
  LAnswers: string;
  LBody: TJSONObject;
  LValue: TJSONValue;
begin
  LBody := TBookingRepository.ReadRequest(ABody, [C_JSON_ANSWERS]);
  try
    LValue := LBody.GetValue(C_JSON_ANSWERS);
    if not (LValue is TJSONArray) then
      raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, '"answers" must be a list');
    // Yordam listeyi JSON metni olarak alır; satırları kendisi denetler.
    LAnswers := LValue.ToJSON;
    LBody.RemovePair(C_JSON_ANSWERS).Free;
    LBody.AddPair(C_JSON_ANSWERS, LAnswers);
    Result := TBookingRepository.Execute(C_PROC_ANSWERS, Caller, LBody, ['']);
  finally
    LBody.Free;
  end;
end;

end.
