unit uBookingMailer;

interface

uses
  System.SysUtils;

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
    /// Müşterinin ayarlarından: SMTP2GO şablonu ve şablona yazılabilen değerler
    TemplateID: string;
    CompanyName: string;
    PortalUrl: string;
  end;

  /// Gönderimin sonucu ([booking].[FinishConfirmationMail])
  TMailOutcome = record
    /// C_MAIL_NOT_TRIED, C_MAIL_SENT, C_MAIL_FAILED ya da C_MAIL_UNKNOWN
    Status: Integer;
    ErrorText: string;
    ProviderID: string;
    /// Sorun bu maile özgü değil (anahtar, sınır, sağlayıcı ya da ağ); sıradaki mail hemen denenmez.
    IsServiceDown: Boolean;
  end;

  /// Sağlayıcıya bağlanılamıyorsa exception fırlatır; hiçbir şey göndermez.
  TMailProbe = reference to procedure;

  /// Mail hâlâ gönderilebilir mi
  TMailGate = reference to function: Boolean;

  /// Gövdeyi sağlayıcıya gönderir ve HTTP kodunu döndürür. Testler sahtesini verir.
  TMailPost = reference to function(const ABody: string; out AContent: string): Integer;

  /// Otele giden rezervasyon maili. Sağlayıcı SMTP2GO'dur; metin müşterinin hesabındaki şablonlardadır (ayarlar).
  /// Şablona otelin adı, oda sayısı, firma adı ve portalın adresi verilir; ayrıntı otel portalındadır.
  /// Sağlayıcı değişirse yalnızca bu unit değişir.
  /// Anahtar istek gövdesindedir; gövde, alıcılar ve hata metni loglanmaz.
  /// Sonuç kesin değilse C_MAIL_UNKNOWN döner: mail gitmiş olabilir, kendiliğinden yinelenmez.
  TBookingMailer = class
  strict private
    class function Outcome(AStatus: Integer; const AErrorText: string; AIsServiceDown: Boolean): TMailOutcome; static;
    class function ReadAccepted(const AContent: string): TMailOutcome; static;
    class function ReadError(const AContent: string): string; static;
    class function IsReachable(const AProbe: TMailProbe; out AError: string): Boolean; static;
    class function ToTestAddress(const ABody: string; const ATestAddress: string): string; static;
    class function PostMail(const ABody: string; const APost: TMailPost): TMailOutcome; static;
  public
    class function RequestBody(const AMail: TBookingMail; const AKey: string; const ASender: string): string; static;
    class function ReadOutcome(AStatusCode: Integer; const AContent: string): TMailOutcome; static;
    /// Sırayla: bağlantı denenir (olmazsa C_MAIL_FAILED), AGate sorulur (False ise C_MAIL_NOT_TRIED), mail gönderilir.
    /// Gönderim cevapsız kalırsa C_MAIL_UNKNOWN: hata metninden gövdenin gidip gitmediği anlaşılamaz.
    /// ATestAddress: SendBody'deki gibi.
    class function Send(const AMail: TBookingMail; const AKey: string; const ASender: string;
      const ATestAddress: string; const AProbe: TMailProbe; const AGate: TMailGate;
      const APost: TMailPost): TMailOutcome; static;
    /// Hazır gövdeyi aynı kurallarla gönderir (portalın parola maili, uPortalMail). AKey yalnızca hata metninden silinir.
    /// ATestAddress doluysa gövdedeki bütün alıcılar atılır, mail yalnızca oraya gider ve konusu [TEST] ile başlar.
    class function SendBody(const ABody: string; const AKey: string; const ATestAddress: string;
      const AProbe: TMailProbe; const AGate: TMailGate; const APost: TMailPost): TMailOutcome; static;
    /// Sonucu veritabanına yazar; olmazsa (ör. deadlock) AWait'ten sonra yeniden dener, sonuncunun hatası dışarı çıkar.
    /// AWrite ve AWait denemenin sırasını alır (0'dan). Sonraki denemelerde AIsWritten True ise önceki deneme
    /// yazmıştır.
    class procedure WriteResult(const AWrite: TProc<Integer>; const AWait: TProc<Integer>;
      const AIsWritten: TPredicate<Exception>); static;
    /// Gerçek bağlantı denemesi: sağlayıcının kök adresini okur; anahtar ve mail göndermez.
    class procedure Probe; static;
    /// Gerçek gönderim (HTTPS)
    class function Post(const ABody: string; out AContent: string): Integer; static;
  end;

const
  C_MAIL_NOT_TRIED = 0;
  C_MAIL_SENT      = 1;
  C_MAIL_FAILED    = 2;
  C_MAIL_UNKNOWN   = 3;

  C_MAIL_CANCELLED = 3;

  /// WriteResult en çok bu kadar dener.
  C_WRITE_TRIES = 3;

implementation

uses
  System.Classes,
  System.JSON,
  System.Net.HttpClient,
  System.Net.URLClient;

const
  C_PROBE_URL          = 'https://api.smtp2go.com/';
  C_URL                = 'https://api.smtp2go.com/v3/email/send';
  C_CONTENT_TYPE       = 'application/json';
  // C_ANSWER_TIMEOUT_MS gövdenin gönderimi için de geçerlidir: THTTPClient.SendTimeout isteğe geçmez.
  C_CONNECT_TIMEOUT_MS = 5000;
  C_ANSWER_TIMEOUT_MS  = 15000;
  C_HTTP_OK            = 200;
  C_HTTP_BAD_REQUEST   = 400;
  C_HTTP_SERVER_ERROR  = 500;
  C_HTTP_UNAVAILABLE   = 503;
  C_MAX_ERROR          = 400;
  C_MAX_PROVIDER_ID    = 60;
  C_SUBJECT_CHANGED    = 'Yeni Rezervasyon Bildirimi';
  C_SUBJECT_CANCELLED  = 'Rezervasyon İptal Bildirimi';
  C_SUBJECT_TEST       = '[TEST] ';
  C_PARTNER_NAME       = '%s yetkilisi';
  C_NO_RESULT          = 'The mail service gave no readable answer.';
  C_NOT_CONNECTED      = 'The mail service could not be reached. ';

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
  LTo: TJSONArray;
begin
  if AMail.MailType = C_MAIL_CANCELLED then
    LSubject := C_SUBJECT_CANCELLED
  else
    LSubject := C_SUBJECT_CHANGED;
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('api_key', Trim(AKey));
    LBody.AddPair('sender', Trim(ASender));
    LBody.AddPair('subject', LSubject);
    LBody.AddPair('template_id', Trim(AMail.TemplateID));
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
    LData.AddPair('CompanyName', Trim(AMail.CompanyName));
    LData.AddPair('PortalUrl', Trim(AMail.PortalUrl));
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

class function TBookingMailer.IsReachable(const AProbe: TMailProbe; out AError: string): Boolean;
begin
  AError := '';
  try
    AProbe();
    Result := True;
  except
    on E: Exception do
    begin
      AError := E.Message;
      Result := False;
    end;
  end;
end;

class function TBookingMailer.PostMail(const ABody: string; const APost: TMailPost): TMailOutcome;
var
  LContent: string;
  LStatusCode: Integer;
begin
  try
    LStatusCode := APost(ABody, LContent);
    Result      := ReadOutcome(LStatusCode, LContent);
  except
    on E: Exception do
      Result := Outcome(C_MAIL_UNKNOWN, E.Message, True);
  end;
end;

class function TBookingMailer.Send(const AMail: TBookingMail; const AKey: string; const ASender: string;
  const ATestAddress: string; const AProbe: TMailProbe; const AGate: TMailGate;
  const APost: TMailPost): TMailOutcome;
begin
  Result := SendBody(RequestBody(AMail, AKey, ASender), AKey, ATestAddress, AProbe, AGate, APost);
end;

class function TBookingMailer.ToTestAddress(const ABody: string; const ATestAddress: string): string;
var
  LBody: TJSONObject;
  LJson: TJSONValue;
  LSubject: string;
  LTo: TJSONArray;
begin
  LJson := TJSONObject.ParseJSONValue(ABody);
  try
    if not (LJson is TJSONObject) then
      raise EArgumentException.Create('The mail body is not a JSON object.');
    LBody    := TJSONObject(LJson);
    LSubject := LBody.GetValue<string>('subject', '');
    LBody.RemovePair('to').Free;
    LBody.RemovePair('cc').Free;
    LBody.RemovePair('bcc').Free;
    LBody.RemovePair('subject').Free;
    LTo := TJSONArray.Create;
    LBody.AddPair('to', LTo);
    LTo.Add(Trim(ATestAddress));
    LBody.AddPair('subject', C_SUBJECT_TEST + LSubject);
    Result := LBody.ToJSON;
  finally
    LJson.Free;
  end;
end;

class function TBookingMailer.SendBody(const ABody: string; const AKey: string; const ATestAddress: string;
  const AProbe: TMailProbe; const AGate: TMailGate; const APost: TMailPost): TMailOutcome;
var
  LBody: string;
  LError: string;
begin
  LBody := ABody;
  if Trim(ATestAddress) <> '' then
    LBody := ToTestAddress(ABody, ATestAddress);
  if not IsReachable(AProbe, LError) then
    Result := Outcome(C_MAIL_FAILED, C_NOT_CONNECTED + LError, True)
  else if not AGate() then
    Result := Outcome(C_MAIL_NOT_TRIED, '', False)
  else
    Result := PostMail(LBody, APost);
  // Hata metni ekranda görünür; sağlayıcı anahtarı geri yazarsa oraya çıkmaz.
  if Trim(AKey) <> '' then
    Result.ErrorText := Result.ErrorText.Replace(Trim(AKey), '***');
end;

class procedure TBookingMailer.WriteResult(const AWrite: TProc<Integer>; const AWait: TProc<Integer>;
  const AIsWritten: TPredicate<Exception>);
var
  LIsDone: Boolean;
  LTry: Integer;
begin
  LIsDone := False;
  LTry    := 0;
  while not LIsDone do
  begin
    try
      AWrite(LTry);
      LIsDone := True;
    except
      on E: Exception do
      begin
        LIsDone := (LTry > 0) and AIsWritten(E);
        if not LIsDone and (LTry >= C_WRITE_TRIES - 1) then
          raise;
      end;
    end;
    if not LIsDone then
    begin
      AWait(LTry);
      Inc(LTry);
    end;
  end;
end;

class procedure TBookingMailer.Probe;
var
  LClient: THTTPClient;
  LResponse: IHTTPResponse;
begin
  LClient := THTTPClient.Create;
  try
    LClient.ConnectionTimeout := C_CONNECT_TIMEOUT_MS;
    LClient.ResponseTimeout   := C_CONNECT_TIMEOUT_MS;
    LClient.HandleRedirects   := False;
    // HTTP kodu ne olursa olsun bağlantı kurulmuştur.
    LResponse := LClient.Head(C_PROBE_URL);
  finally
    LResponse := nil;
    LClient.Free;
  end;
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
