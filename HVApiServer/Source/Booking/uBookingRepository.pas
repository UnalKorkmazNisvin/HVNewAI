unit uBookingRepository;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  FireDAC.Comp.Client;

type
  /// Çağıran: token'daki kullanıcı ya da entegratörün anahtarı. Biri doludur, öteki yordama NULL gider.
  TBookingCaller = record
    UsersID: Integer;
    ApiKeyID: Integer;
    Terminal: string;
    class function FromToken: TBookingCaller; static;
    /// X-Api-Key başlığındaki anahtar; geçersizse HTTP 401.
    class function FromApiKey: TBookingCaller; static;
  end;

  /// bookings/... ve integration/bookings/... uçlarının ortak işi: gövdeyi okur, [booking] yordamını çağırır,
  /// sonuç kümelerini JSON'a çevirir. Yetki ve iş kuralları yordamlardadır (Sql\130, Sql\131); hatayı uApiErrorMapper çevirir.
  TBookingRepository = class
  strict private
    class function ReadBody(ABody: TStream): string; static;
    class function ToStream(const AText: string): TStream; static;
    class procedure SetOwn(AProc: TFDStoredProc; const AName: string; const AValue: Variant); static;
    /// Parametreler: önce gövdedeki aynı adlı alanlar, sonra gövdenin değiştiremeyeceği değerler (kayıt numarası,
    /// kullanıcı, anahtar).
    class procedure Bind(AProc: TFDStoredProc; const ACaller: TBookingCaller; ABookingID: Integer;
      ABody: TJSONObject); static;
    /// Sonuç kümeleri sırayla ASets adlarıyla yazılır; adı boş olanın ilk satırı yanıtın kendisidir.
    class function ReadSets(AProc: TFDStoredProc; const ASets: array of string): string; static;
    class function Run(const AProcName: string; const ACaller: TBookingCaller; ABookingID: Integer;
      ABody: TJSONObject; const ADocument: string; const ASets: array of string): TStream; static;
  public
    /// Güncellemede 0 yeni kayıt açardı: kayıt numarası pozitif değilse HTTP 400.
    /// "confirmationIDs" dizisini yordamın beklediği virgüllü listeye çevirir ve yordamı çalıştırır.
    class function RunForConfirmations(const AProc: string; const ACaller: TBookingCaller; ABody: TStream;
      const AFields: array of string): TStream; static;
    class procedure RequireId(ABookingID: Integer); static;
    /// Otel portalının (uHotelPortalRepository) ortak yolu: gövdeyi çözer (dönen nesneyi çağıran serbest bırakır) ve
    /// verilen [booking] yordamını çalıştırır.
    class function ReadRequest(ABody: TStream; const AFields: array of string): TJSONObject; static;
    class function Execute(const AProcName: string; const ACaller: TBookingCaller; ABody: TJSONObject;
      const ASets: array of string): TStream; static;
    /// Tek satırda [Document] döndüren okuma yordamı (GetBooking, GetBookingGuests)
    class function ReadDocument(const AProcName: string; const ACaller: TBookingCaller; ABookingID: Integer;
      const ALanguage: string): TStream; static;
    /// ABookingID 0: yeni kayıt
    class function Save(const ACaller: TBookingCaller; ABookingID: Integer; ABody: TStream): TStream; static;
    class function CancelPreview(const ACaller: TBookingCaller; ABookingID: Integer): TStream; static;
    class function Cancel(const ACaller: TBookingCaller; ABookingID: Integer; ABody: TStream): TStream; static;
    class function Reopen(const ACaller: TBookingCaller; ABookingID: Integer; ABody: TStream): TStream; static;
    class function NoShow(const ACaller: TBookingCaller; ABookingID: Integer; ABody: TStream): TStream; static;
    class function SetLock(const ACaller: TBookingCaller; ABookingID: Integer; ABody: TStream;
      AIsLocked: Boolean): TStream; static;
    /// Otele telefonla ya da portaldan bildirilen teyit istekleri; sunucu hiçbir şey göndermez.
    class function ConfirmationsSent(const ACaller: TBookingCaller; ABody: TStream): TStream; static;
    /// Maili gönderilemeyen ya da sonucu bilinmeyen istekler yeniden sıraya girer; maili uBookingJobs gönderir.
    class function ConfirmationsMailAgain(const ACaller: TBookingCaller; ABody: TStream): TStream; static;
    /// Otelin elle yazılan cevabı
    class function ConfirmationAnswer(const ACaller: TBookingCaller; AConfirmationID: Integer;
      ABody: TStream): TStream; static;
  end;

const
  C_PROC_BOOKING = 'GetBooking';
  C_PROC_GUESTS  = 'GetBookingGuests';

implementation

uses
  System.Variants,
  FireDAC.Stan.Param,
  XData.Server.Module,
  XData.Sys.Exceptions,
  uApiDatabase,
  uApiKeys,
  uApiRequestInfo,
  uApiStoredProc,
  uBookingJson,
  uEntityRepository;

const
  C_BAD_VALUE         = 'One of the values of the request is not valid';
  C_CONTENT_TYPE      = 'application/json; charset=utf-8';
  C_HTTP_BAD_REQUEST  = 400;
  C_HTTP_NOT_FOUND    = 404;
  C_HTTP_TOO_LARGE    = 413;
  C_HTTP_UNAUTHORIZED = 401;
  // Kalabalık grup rezervasyonu (yüzlerce misafir) sığar.
  C_MAX_BODY          = 1048576;
  C_READ_CHUNK        = 8192;
  C_MAX_TERMINAL      = 60;
  C_MAX_LANGUAGE      = 3;
  C_SCHEMA            = 'booking';
  C_PROC_SAVE         = 'SaveBooking';
  C_PROC_CANCEL       = 'CancelBooking';
  C_PROC_REOPEN       = 'ReopenBooking';
  C_PROC_NO_SHOW      = 'SetNoShow';
  C_PROC_LOCK         = 'SetBookingLock';
  C_PROC_PREVIEW      = 'GetCancelPreview';
  C_PROC_SENT         = 'SetConfirmationsSent';
  C_PROC_MAIL_AGAIN   = 'RetryConfirmationMails';
  C_PROC_ANSWER       = 'SetConfirmationAnswer';
  C_FIELD_DOCUMENT    = 'Document';
  C_JSON_ROOM_IDS     = 'bookingRoomIDs';
  C_JSON_IS_LOCKED    = 'isLocked';
  C_JSON_CONFIRM_ID   = 'confirmationID';
  C_JSON_CONFIRM_IDS  = 'confirmationIDs';
  C_JSON_LANGUAGE     = 'language';
  C_PARAM_PREFIX      = '@';

{ TBookingCaller }

class function TBookingCaller.FromToken: TBookingCaller;
begin
  Result          := Default(TBookingCaller);
  Result.UsersID  := TApiRequestInfo.UsersID;
  Result.Terminal := TApiRequestInfo.ClientTerminal;
end;

class function TBookingCaller.FromApiKey: TBookingCaller;
var
  LInfo: TApiKeyInfo;
begin
  if not TApiKeys.Find(TXDataOperationContext.Current.Request.Headers.Get(C_HEADER_API_KEY), LInfo) then
    raise EXDataHttpException.Create(C_HTTP_UNAUTHORIZED, 'The API key is missing or not valid');
  Result          := Default(TBookingCaller);
  Result.ApiKeyID := LInfo.ApiKeyID;
  // Kaydın izinde anahtar görünsün: "API-3 10.0.0.5". Entegratörün gönderdiği makine adına bakılmaz.
  Result.Terminal := Copy(Format('API-%d %s', [LInfo.ApiKeyID, TXDataOperationContext.Current.Request.RemoteIp]), 1,
    C_MAX_TERMINAL);
end;

{ TBookingRepository }

class procedure TBookingRepository.RequireId(ABookingID: Integer);
begin
  if ABookingID <= 0 then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Id is required');
end;

/// Sınırı aşan gövde belleğe tamamen alınmadan 413 ile reddedilir. Akış XData'nındır; serbest bırakılmaz.
class function TBookingRepository.ReadBody(ABody: TStream): string;
var
  LBuffer: TBytesStream;
  LChunk: TBytes;
  LRead: Integer;
begin
  Result := '';
  if ABody = nil then
    Exit;
  LBuffer := TBytesStream.Create;
  try
    SetLength(LChunk, C_READ_CHUNK);
    repeat
      LRead := ABody.Read(LChunk[0], Length(LChunk));
      if LRead > 0 then
        LBuffer.WriteBuffer(LChunk[0], LRead);
      if LBuffer.Size > C_MAX_BODY then
        raise EXDataHttpException.Create(C_HTTP_TOO_LARGE, 'The request body is larger than 1 MB');
    until LRead <= 0;
    try
      Result := TEncoding.UTF8.GetString(LBuffer.Bytes, 0, LBuffer.Size);
    except
      on E: EEncodingError do
        raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'The request body must be UTF-8');
    end;
  finally
    LBuffer.Free;
  end;
  if (Result <> '') and (Result[1] = #$FEFF) then
    Delete(Result, 1, 1);
end;

class function TBookingRepository.ToStream(const AText: string): TStream;
begin
  // Akışı XData serbest bırakır.
  Result := TBytesStream.Create(TEncoding.UTF8.GetBytes(AText));
  TXDataOperationContext.Current.Response.Headers.SetValue('content-type', C_CONTENT_TYPE);
end;

/// Yordamda bu adla parametre yoksa bir şey yapmaz.
class procedure TBookingRepository.SetOwn(AProc: TFDStoredProc; const AName: string; const AValue: Variant);
var
  LParam: TFDParam;
begin
  LParam := AProc.FindParam(C_PARAM_PREFIX + AName);
  if LParam = nil then
    LParam := AProc.FindParam(AName);
  if LParam <> nil then
  begin
    if VarIsNull(AValue) then
      LParam.Clear
    else
      LParam.Value := AValue;
  end;
end;

class procedure TBookingRepository.Bind(AProc: TFDStoredProc; const ACaller: TBookingCaller; ABookingID: Integer;
  ABody: TJSONObject);

  function IdOrNull(AID: Integer): Variant;
  begin
    if AID > 0 then
      Result := AID
    else
      Result := Null;
  end;

var
  LRoomIDs: string;
  LValues: TEntityServerValues;
begin
  LValues          := Default(TEntityServerValues);
  LValues.Terminal := ACaller.Terminal;
  TEntityRepository.BindParams(AProc.Params, Default(TEntityInfo), ABody, LValues);
  LRoomIDs := TBookingJson.IdList(ABody, C_JSON_ROOM_IDS);
  if LRoomIDs = '' then
    SetOwn(AProc, 'BookingRoomIDs', Null)
  else
    SetOwn(AProc, 'BookingRoomIDs', LRoomIDs);
  SetOwn(AProc, 'BookingID', IdOrNull(ABookingID));
  SetOwn(AProc, 'UserId', IdOrNull(ACaller.UsersID));
  SetOwn(AProc, 'ApiKeyID', IdOrNull(ACaller.ApiKeyID));
  SetOwn(AProc, 'IsQuiet', 0);
end;

class function TBookingRepository.ReadSets(AProc: TFDStoredProc; const ASets: array of string): string;
var
  LIndex: Integer;
  LResult: TJSONObject;
begin
  LResult := TJSONObject.Create;
  try
    // AutoClose açıkken FireDAC komutu ilk kümenin sonunda kapatır; sonraki kümeler okunamaz.
    AProc.FetchOptions.AutoClose := False;
    AProc.Open;
    for LIndex := Low(ASets) to High(ASets) do
    begin
      if AProc.Active then
      begin
        if ASets[LIndex] <> '' then
          LResult.AddPair(ASets[LIndex], TBookingJson.RowsToArray(AProc))
        else if not AProc.Eof then
          TBookingJson.AddRow(LResult, AProc);
        // Son kümeden sonra da çağrılır: yordam COMMIT'i kümelerden sonra yapar, oradaki hata böyle görülür.
        AProc.NextRecordSet;
      end;
    end;
    Result := LResult.ToJSON;
  finally
    LResult.Free;
  end;
end;

class function TBookingRepository.Run(const AProcName: string; const ACaller: TBookingCaller; ABookingID: Integer;
  ABody: TJSONObject; const ADocument: string; const ASets: array of string): TStream;
var
  LConnection: TFDConnection;
  LProc: TFDStoredProc;
begin
  LConnection := TApiDatabase.NewConnection;
  try
    LProc := TApiStoredProc.New(LConnection, C_SCHEMA, AProcName);
    try
      try
        Bind(LProc, ACaller, ABookingID, ABody);
        SetOwn(LProc, C_FIELD_DOCUMENT, ADocument);
        Result := ToStream(ReadSets(LProc, ASets));
      except
        on E: EBookingRequest do
          raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, E.Message);
        on E: EEntityData do
          raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, E.Message);
        // Sayı beklenen alanda metin: FireDAC çevirirken hata verir, yordam çalışmaz.
        on E: EConvertError do
          raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, C_BAD_VALUE);
        on E: EVariantError do
          raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, C_BAD_VALUE);
      end;
    finally
      LProc.Free;
    end;
  finally
    LConnection.Free;
  end;
end;

/// Gövdeyi okuyup çözer; anlaşılamayan gövde HTTP 400'dür. Dönen nesneyi çağıran serbest bırakır.
function ParseRequest(const AText: string; const AFields: array of string): TJSONObject;
begin
  try
    Result := TBookingJson.ParseBody(AText, AFields);
  except
    on E: EBookingRequest do
      raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, E.Message);
  end;
end;

class function TBookingRepository.ReadRequest(ABody: TStream; const AFields: array of string): TJSONObject;
begin
  Result := ParseRequest(ReadBody(ABody), AFields);
end;

class function TBookingRepository.Execute(const AProcName: string; const ACaller: TBookingCaller;
  ABody: TJSONObject; const ASets: array of string): TStream;
begin
  Result := Run(AProcName, ACaller, 0, ABody, '', ASets);
end;

class function TBookingRepository.ReadDocument(const AProcName: string; const ACaller: TBookingCaller;
  ABookingID: Integer; const ALanguage: string): TStream;
var
  LBody: TJSONObject;
  LConnection: TFDConnection;
  LProc: TFDStoredProc;
begin
  LBody := TJSONObject.Create;
  try
    if ALanguage <> '' then
      LBody.AddPair(C_JSON_LANGUAGE, Copy(ALanguage, 1, C_MAX_LANGUAGE));
    LConnection := TApiDatabase.NewConnection;
    try
      LProc := TApiStoredProc.New(LConnection, C_SCHEMA, AProcName);
      try
        Bind(LProc, ACaller, ABookingID, LBody);
        LProc.Open;
        if LProc.Eof or LProc.FieldByName(C_FIELD_DOCUMENT).IsNull then
          raise EXDataHttpException.Create(C_HTTP_NOT_FOUND, 'The booking was not found');
        Result := ToStream(LProc.FieldByName(C_FIELD_DOCUMENT).AsString);
      finally
        LProc.Free;
      end;
    finally
      LConnection.Free;
    end;
  finally
    LBody.Free;
  end;
end;

class function TBookingRepository.Save(const ACaller: TBookingCaller; ABookingID: Integer; ABody: TStream): TStream;
var
  LBody: TJSONObject;
  LText: string;
begin
  LText := ReadBody(ABody);
  if Trim(LText) = '' then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'The request body is empty');
  // Alanları yordam denetler; burada yalnızca rowVersion okunur.
  LBody := ParseRequest(LText, []);
  try
    // Kayıtta böyle bir alan yoktur; Bind onu iptaldeki gibi denetlemesin.
    LBody.RemovePair(C_JSON_ROOM_IDS).Free;
    Result := Run(C_PROC_SAVE, ACaller, ABookingID, LBody, LText, ['', 'rooms']);
  finally
    LBody.Free;
  end;
end;

class function TBookingRepository.CancelPreview(const ACaller: TBookingCaller; ABookingID: Integer): TStream;
var
  LBody: TJSONObject;
begin
  LBody := TJSONObject.Create;
  try
    Result := Run(C_PROC_PREVIEW, ACaller, ABookingID, LBody, '', ['penalties']);
  finally
    LBody.Free;
  end;
end;

class function TBookingRepository.Cancel(const ACaller: TBookingCaller; ABookingID: Integer;
  ABody: TStream): TStream;
var
  LBody: TJSONObject;
begin
  LBody := ParseRequest(ReadBody(ABody), ['rowVersion', C_JSON_ROOM_IDS, 'reasonID', 'notes', 'penaltyNights']);
  try
    Result := Run(C_PROC_CANCEL, ACaller, ABookingID, LBody, '', ['', 'penalties']);
  finally
    LBody.Free;
  end;
end;

class function TBookingRepository.Reopen(const ACaller: TBookingCaller; ABookingID: Integer;
  ABody: TStream): TStream;
var
  LBody: TJSONObject;
begin
  LBody := ParseRequest(ReadBody(ABody), ['rowVersion', C_JSON_ROOM_IDS, 'reasonID', 'notes', 'overrideReason']);
  try
    Result := Run(C_PROC_REOPEN, ACaller, ABookingID, LBody, '', ['']);
  finally
    LBody.Free;
  end;
end;

class function TBookingRepository.NoShow(const ACaller: TBookingCaller; ABookingID: Integer;
  ABody: TStream): TStream;
var
  LBody: TJSONObject;
begin
  LBody := ParseRequest(ReadBody(ABody), ['rowVersion', 'bookingRoomID', 'buyingNights', 'sellingNights', 'dateFrom',
    'isOneWayTransfer', 'notes']);
  try
    Result := Run(C_PROC_NO_SHOW, ACaller, ABookingID, LBody, '', ['', 'penalties']);
  finally
    LBody.Free;
  end;
end;

class function TBookingRepository.SetLock(const ACaller: TBookingCaller; ABookingID: Integer; ABody: TStream;
  AIsLocked: Boolean): TStream;
var
  LBody: TJSONObject;
begin
  LBody := ParseRequest(ReadBody(ABody), ['rowVersion', C_JSON_ROOM_IDS, 'notes']);
  try
    LBody.AddPair(C_JSON_IS_LOCKED, TJSONBool.Create(AIsLocked));
    Result := Run(C_PROC_LOCK, ACaller, ABookingID, LBody, '', ['']);
  finally
    LBody.Free;
  end;
end;

class function TBookingRepository.RunForConfirmations(const AProc: string; const ACaller: TBookingCaller;
  ABody: TStream; const AFields: array of string): TStream;
var
  LBody: TJSONObject;
  LIDs: string;
begin
  LBody := ParseRequest(ReadBody(ABody), AFields);
  try
    try
      LIDs := TBookingJson.IdList(LBody, C_JSON_CONFIRM_IDS);
    except
      on E: EBookingRequest do
        raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, E.Message);
    end;
    // Yordam virgüllü liste bekler; boş listeyi 400 ile kendisi reddeder.
    LBody.RemovePair(C_JSON_CONFIRM_IDS).Free;
    LBody.AddPair(C_JSON_CONFIRM_IDS, LIDs);
    Result := Run(AProc, ACaller, 0, LBody, '', ['']);
  finally
    LBody.Free;
  end;
end;

class function TBookingRepository.ConfirmationsSent(const ACaller: TBookingCaller; ABody: TStream): TStream;
begin
  Result := RunForConfirmations(C_PROC_SENT, ACaller, ABody, [C_JSON_CONFIRM_IDS, 'channelID']);
end;

class function TBookingRepository.ConfirmationsMailAgain(const ACaller: TBookingCaller; ABody: TStream): TStream;
begin
  Result := RunForConfirmations(C_PROC_MAIL_AGAIN, ACaller, ABody, [C_JSON_CONFIRM_IDS]);
end;

class function TBookingRepository.ConfirmationAnswer(const ACaller: TBookingCaller; AConfirmationID: Integer;
  ABody: TStream): TStream;
var
  LBody: TJSONObject;
begin
  LBody := ParseRequest(ReadBody(ABody), ['rowVersion', 'isConfirmed', 'confirmationNo', 'reason']);
  try
    LBody.AddPair(C_JSON_CONFIRM_ID, TJSONNumber.Create(AConfirmationID));
    Result := Run(C_PROC_ANSWER, ACaller, 0, LBody, '', ['']);
  finally
    LBody.Free;
  end;
end;

end.
