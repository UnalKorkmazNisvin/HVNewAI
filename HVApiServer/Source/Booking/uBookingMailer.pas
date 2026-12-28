unit uBookingMailer;

interface

type
  /// Sıradaki otel maili ([booking].[TakeConfirmationMail])
  TBookingMail = record
    MailID: Integer;
    HotelID: Integer;
    /// 1 yeni ve değişen odalar, 3 iptaller
    MailType: Integer;
    Requests: Integer;
    HotelName: string;
    /// ';' ile ayrılmış adresler
    Recipients: string;
  end;

  /// Gönderimin sonucu ([booking].[FinishConfirmationMail])
  TMailOutcome = record
    /// C_MAIL_SENT, C_MAIL_FAILED ya da C_MAIL_UNKNOWN
    Status: Integer;
    ErrorText: string;
    ProviderID: string;
    /// Sorun bu maile özgü değil (anahtar, sınır, sağlayıcı ya da ağ); sıradaki mail hemen denenmez.
    IsServiceDown: Boolean;
  end;

  /// Gövdeyi sağlayıcıya gönderir ve HTTP kodunu döndürür. Testler sahtesini verir.
  TMailPost = reference to function(const ABody: string; out AContent: string): Integer;

  /// Otele giden rezervasyon maili. Sağlayıcı SMTP2GO'dur; metin oradaki şablonlardadır (eski programın şablonları),
  /// maile otelin adı ve oda sayısı yazılır, ayrıntı otel portalındadır. Sağlayıcı değişirse yalnızca bu unit değişir.
  /// Anahtar istek gövdesindedir; gövde, alıcılar ve hata metni loglanmaz.
  /// Sonuç kesin değilse C_MAIL_UNKNOWN döner: mail gitmiş olabilir, kendiliğinden yinelenmez.
  TBookingMailer = class
  strict private
    class function Outcome(AStatus: Integer; const AErrorText: string; AIsServiceDown: Boolean): TMailOutcome; static;
    class function ReadAccepted(const AContent: string): TMailOutcome; static;
    class function ReadError(const AContent: string): string; static;
  public
    class function RequestBody(const AMail: TBookingMail; const AKey: string; const ASender: string): string; static;
    class function ReadOutcome(AStatusCode: Integer; const AContent: string): TMailOutcome; static;
    /// İstek cevapsız kaldı: yalnızca sunucuya hiç ulaşılamadığı biliniyorsa C_MAIL_FAILED.
    class function ReadException(const AMessage: string): TMailOutcome; static;
    class function Send(const AMail: TBookingMail; const AKey: string; const ASender: string;
      const APost: TMailPost): TMailOutcome; static;
    /// Gerçek gönderim (HTTPS)
    class function Post(const ABody: string; out AContent: string): Integer; static;
  end;

const
  C_MAIL_SENT    = 1;
  C_MAIL_FAILED  = 2;
  C_MAIL_UNKNOWN = 3;

  C_MAIL_CANCELLED = 3;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Net.HttpClient,
  System.Net.URLClient;

const
  C_URL                = 'https://api.smtp2go.com/v3/email/send';
  C_CONTENT_TYPE       = 'application/json';
  C_CONNECT_TIMEOUT_MS = 5000;
  C_SEND_TIMEOUT_MS    = 5000;
  C_ANSWER_TIMEOUT_MS  = 15000;
  C_HTTP_OK            = 200;
  C_HTTP_BAD_REQUEST   = 400;
  C_HTTP_SERVER_ERROR  = 500;
  C_HTTP_UNAVAILABLE   = 503;
  C_MAX_ERROR          = 400;
  C_MAX_PROVIDER_ID    = 60;
  C_TEMPLATE_CHANGED   = '0193537';
  C_TEMPLATE_CANCELLED = '4725770';
  C_SUBJECT_CHANGED    = 'Yeni Rezervasyon Bildirimi';
  C_SUBJECT_CANCELLED  = 'Rezervasyon İptal Bildirimi';
  C_PARTNER_NAME       = '%s yetkilisi';
  C_NO_RESULT          = 'The mail service gave no readable answer.';
  // WinHTTP: ad çözülemedi, bağlanılamadı, TLS kurulamadı. Üçünde de gövde gönderilmemiştir.
  C_NOT_CONNECTED: array[0..2] of string = ('(12007)', '(12029)', '(12175)');

class function TBookingMailer.Outcome(AStatus: Integer; const AErrorText: string;
  AIsServiceDown: Boolean): TMailOutcome;
begin
  Result               := Default(TMailOutcome);
  Result.Status        := AStatus;
  Result.ErrorText     := Copy(Trim(AErrorText), 1, C_MAX_ERROR);
  Result.IsServiceDown := AIsServiceDown;
end;

class function TBookingMailer.RequestBody(const AMail: TBookingMail; const AKey: string;
  const ASender: string): string;
var
  LAddress: string;
  LBody: TJSONObject;
  LData: TJSONObject;
  LSubject: string;
  LTemplate: string;
  LTo: TJSONArray;
begin
  if AMail.MailType = C_MAIL_CANCELLED then
  begin
    LSubject  := C_SUBJECT_CANCELLED;
    LTemplate := C_TEMPLATE_CANCELLED;
  end
  else
  begin
    LSubject  := C_SUBJECT_CHANGED;
    LTemplate := C_TEMPLATE_CHANGED;
  end;
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('api_key', Trim(AKey));
    LBody.AddPair('sender', Trim(ASender));
    LBody.AddPair('subject', LSubject);
    LBody.AddPair('template_id', LTemplate);
    LTo := TJSONArray.Create;
    LBody.AddPair('to', LTo);
    for LAddress in AMail.Recipients.Split([';']) do
    begin
      if Trim(LAddress) <> '' then
        LTo.Add(Trim(LAddress));
    end;
    LData := TJSONObject.Create;
    LBody.AddPair('template_data', LData);
    LData.AddPair('PartnerName', Format(C_PARTNER_NAME, [AMail.HotelName]));
    LData.AddPair('NewCount', IntToStr(AMail.Requests));
    Result := LBody.ToJSON;
  finally
    LBody.Free;
  end;
end;

/// Hata cevabı: {"data":{"error":"...","error_code":"..."}}
class function TBookingMailer.ReadError(const AContent: string): string;
var
  LData: TJSONObject;
  LJson: TJSONValue;
begin
  Result := '';
  LJson  := TJSONObject.ParseJSONValue(AContent);
  try
    if (LJson is TJSONObject) and LJson.TryGetValue<TJSONObject>('data', LData) then
      Result := Trim(LData.GetValue<string>('error_code', '') + ' ' + LData.GetValue<string>('error', ''));
  finally
    LJson.Free;
  end;
end;

/// Kabul cevabı: {"data":{"succeeded":1,"failed":0,"failures":[],"email_id":"..."}}
class function TBookingMailer.ReadAccepted(const AContent: string): TMailOutcome;
var
  LData: TJSONObject;
  LFailures: TJSONArray;
  LJson: TJSONValue;
  LSucceeded: Integer;
  LText: string;
begin
  Result := Outcome(C_MAIL_UNKNOWN, C_NO_RESULT, False);
  LJson  := TJSONObject.ParseJSONValue(AContent);
  try
    if (LJson is TJSONObject) and LJson.TryGetValue<TJSONObject>('data', LData)
      and LData.TryGetValue<Integer>('succeeded', LSucceeded) then
    begin
      LText := '';
      if LData.TryGetValue<TJSONArray>('failures', LFailures) and (LFailures.Count > 0) then
        LText := LFailures.ToJSON;
      if LSucceeded > 0 then
        Result := Outcome(C_MAIL_SENT, LText, False)
      else if LText <> '' then
        Result := Outcome(C_MAIL_FAILED, LText, False)
      else
        Result := Outcome(C_MAIL_FAILED, 'The mail service accepted no recipient.', False);
      Result.ProviderID := Copy(LData.GetValue<string>('email_id', ''), 1, C_MAX_PROVIDER_ID);
    end;
  finally
    LJson.Free;
  end;
end;

class function TBookingMailer.ReadOutcome(AStatusCode: Integer; const AContent: string): TMailOutcome;
var
  LStatus: Integer;
begin
  if AStatusCode = C_HTTP_OK then
    Exit(ReadAccepted(AContent));
  // 503 dışındaki 5xx'te mail kuyruğa girmiş olabilir.
  if (AStatusCode >= C_HTTP_SERVER_ERROR) and (AStatusCode <> C_HTTP_UNAVAILABLE) then
    LStatus := C_MAIL_UNKNOWN
  else
    LStatus := C_MAIL_FAILED;
  Result := Outcome(LStatus, Format('HTTP %d %s', [AStatusCode, ReadError(AContent)]),
    AStatusCode <> C_HTTP_BAD_REQUEST);
end;

class function TBookingMailer.ReadException(const AMessage: string): TMailOutcome;
var
  LCode: string;
  LStatus: Integer;
begin
  LStatus := C_MAIL_UNKNOWN;
  for LCode in C_NOT_CONNECTED do
  begin
    if AMessage.Contains(LCode) then
      LStatus := C_MAIL_FAILED;
  end;
  Result := Outcome(LStatus, AMessage, True);
end;

class function TBookingMailer.Send(const AMail: TBookingMail; const AKey: string; const ASender: string;
  const APost: TMailPost): TMailOutcome;
var
  LContent: string;
  LStatusCode: Integer;
begin
  try
    LStatusCode := APost(RequestBody(AMail, AKey, ASender), LContent);
    Result      := ReadOutcome(LStatusCode, LContent);
  except
    on E: Exception do
      Result := ReadException(E.Message);
  end;
  // Hata metni ekranda görünür; sağlayıcı anahtarı geri yazarsa oraya çıkmaz.
  if Trim(AKey) <> '' then
    Result.ErrorText := Result.ErrorText.Replace(Trim(AKey), '***');
end;

class function TBookingMailer.Post(const ABody: string; out AContent: string): Integer;
var
  LBody: TStringStream;
  LClient: THTTPClient;
  LResponse: IHTTPResponse;
begin
  LClient := THTTPClient.Create;
  try
    LClient.ConnectionTimeout := C_CONNECT_TIMEOUT_MS;
    LClient.SendTimeout       := C_SEND_TIMEOUT_MS;
    LClient.ResponseTimeout   := C_ANSWER_TIMEOUT_MS;
    LClient.ContentType       := C_CONTENT_TYPE;
    // Gövdede anahtar var; başka adrese yönlendirilmez.
    LClient.HandleRedirects   := False;
    LBody := TStringStream.Create(ABody, TEncoding.UTF8);
    try
      LResponse := LClient.Post(C_URL, LBody);
    finally
      LBody.Free;
    end;
    AContent := LResponse.ContentAsString(TEncoding.UTF8);
    Result   := LResponse.StatusCode;
  finally
    // Yanıt nesnesi istemciden önce bırakılır.
    LResponse := nil;
    LClient.Free;
  end;
end;

end.
