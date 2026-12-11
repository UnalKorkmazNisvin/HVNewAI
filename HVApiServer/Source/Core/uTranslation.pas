unit uTranslation;

interface

uses
  System.SysUtils,
  uApiSettings;

type
  /// Çeviri anahtarı girilmemiş (çeviri kapalı).
  ETranslationNotConfigured = class(Exception);
  /// Dil kodu geçersiz (istemci hatası).
  ETranslationLanguage = class(Exception);
  /// Sağlayıcıya ulaşılamadı ya da sağlayıcı isteği reddetti. Mesaj loga yazılır, istemciye gösterilmez.
  ETranslationFailed = class(Exception);

  /// Metin çevirisi için tek giriş noktası. Sağlayıcı: Azure Translator, Text Translation v3.0
  /// (POST <endpoint>/translate?api-version=3.0&from=..&to=..). Sağlayıcı değişirse yalnızca bu unit değişir.
  /// Ayarlar: TApiSettings.TranslateEndpoint / TranslateRegion / TranslateKey / TranslateTimeoutSeconds.
  /// Anahtar yalnızca istek başlığında gönderilir; loga ve hata mesajlarına yazılmaz.
  TTranslator = class
  strict private
    class function BuildBody(const AText: string): string; static;
    class function BuildUrl(ASettings: TApiSettings; const AFromLanguage: string;
      const AToLanguage: string): string; static;
    class function ProviderCode(const ALanguage: string): string; static;
    class function ReadError(const AContent: string): string; static;
    class function ReadTranslation(const AContent: string): string; static;
  public
    class function IsConfigured(ASettings: TApiSettings): Boolean; static;
    /// AText metnini AFromLanguage dilinden AToLanguage diline çevirir (dil kodları: EN, TR, ...).
    class function Translate(ASettings: TApiSettings; const AText: string; const AFromLanguage: string;
      const AToLanguage: string): string; static;
  end;

implementation

uses
  System.Classes,
  System.Diagnostics,
  System.Generics.Collections,
  System.JSON,
  System.Net.HttpClient,
  System.Net.URLClient,
  System.NetConsts,
  uApiLog;

type
  TLanguageMap = record
    Code: string;
    ProviderCode: string;
  end;

const
  C_API_PATH              = '/translate?api-version=3.0&from=%s&to=%s';
  C_CONTENT_TYPE          = 'application/json; charset=UTF-8';
  C_HEADER_KEY            = 'Ocp-Apim-Subscription-Key';
  C_HEADER_REGION         = 'Ocp-Apim-Subscription-Region';
  C_HEADER_REQUEST_ID     = 'X-RequestId';
  C_CONNECT_TIMEOUT_MS    = 8000;
  C_MS_PER_SECOND         = 1000;
  C_HTTP_OK               = 200;
  C_LANGUAGE_MIN_LENGTH   = 2;
  C_LANGUAGE_MAX_LENGTH   = 3;
  C_ERROR_TEXT_MAX_LENGTH = 300;
  // Sistemdeki dil kodu sağlayıcınınkinden farklı olan diller; diğerlerinde kod küçük harfle aynıdır.
  C_LANGUAGE_MAP: array[0..0] of TLanguageMap = (
    (Code: 'zh'; ProviderCode: 'zh-Hans')
  );

class function TTranslator.IsConfigured(ASettings: TApiSettings): Boolean;
begin
  Result := (ASettings <> nil) and (Trim(ASettings.TranslateKey) <> '') and
    (Trim(ASettings.TranslateEndpoint) <> '');
end;

class function TTranslator.ProviderCode(const ALanguage: string): string;
var
  LChar: Char;
  LIndex: Integer;
begin
  Result := LowerCase(Trim(ALanguage));
  // Kod sorgu metnine yazıldığı için yalnızca 2-3 ASCII harf kabul edilir.
  if (Length(Result) < C_LANGUAGE_MIN_LENGTH) or (Length(Result) > C_LANGUAGE_MAX_LENGTH) then
    raise ETranslationLanguage.CreateFmt('Language code is invalid: %s', [ALanguage]);
  for LChar in Result do
  begin
    if not CharInSet(LChar, ['a'..'z']) then
      raise ETranslationLanguage.CreateFmt('Language code is invalid: %s', [ALanguage]);
  end;
  for LIndex := Low(C_LANGUAGE_MAP) to High(C_LANGUAGE_MAP) do
  begin
    if Result = C_LANGUAGE_MAP[LIndex].Code then
      Result := C_LANGUAGE_MAP[LIndex].ProviderCode;
  end;
end;

class function TTranslator.BuildUrl(ASettings: TApiSettings; const AFromLanguage: string;
  const AToLanguage: string): string;
var
  LEndpoint: string;
begin
  LEndpoint := Trim(ASettings.TranslateEndpoint);
  while LEndpoint.EndsWith('/') do
    LEndpoint := LEndpoint.Substring(0, Length(LEndpoint) - 1);
  Result := LEndpoint + Format(C_API_PATH, [ProviderCode(AFromLanguage), ProviderCode(AToLanguage)]);
end;

class function TTranslator.BuildBody(const AText: string): string;
var
  LArray: TJSONArray;
  LItem: TJSONObject;
begin
  LArray := TJSONArray.Create;
  try
    LItem := TJSONObject.Create;
    LArray.AddElement(LItem);
    LItem.AddPair('Text', AText);
    Result := LArray.ToJSON;
  finally
    LArray.Free;
  end;
end;

class function TTranslator.ReadTranslation(const AContent: string): string;
var
  LItems: TJSONArray;
  LJson: TJSONValue;
  LTranslations: TJSONArray;
begin
  // Yanıt: [{"translations":[{"text":"...","to":"tr"}]}]
  Result := '';
  LJson  := TJSONObject.ParseJSONValue(AContent);
  try
    if (LJson is TJSONArray) and (TJSONArray(LJson).Count > 0) then
    begin
      LItems := TJSONArray(LJson);
      if LItems.Items[0].TryGetValue<TJSONArray>('translations', LTranslations) and
        (LTranslations.Count > 0) then
        Result := LTranslations.Items[0].GetValue<string>('text', '');
    end;
  finally
    LJson.Free;
  end;
  if Result = '' then
    raise ETranslationFailed.Create('Translator returned an unexpected response');
end;

class function TTranslator.ReadError(const AContent: string): string;
var
  LError: TJSONObject;
  LJson: TJSONValue;
begin
  // Hata yanıtı: {"error":{"code":401000,"message":"..."}}
  Result := '';
  LJson  := TJSONObject.ParseJSONValue(AContent);
  try
    if (LJson is TJSONObject) and LJson.TryGetValue<TJSONObject>('error', LError) then
      Result := Format('%s %s', [LError.GetValue<string>('code', ''), LError.GetValue<string>('message', '')]);
  finally
    LJson.Free;
  end;
  if Trim(Result) = '' then
    Result := AContent.Substring(0, C_ERROR_TEXT_MAX_LENGTH);
end;

class function TTranslator.Translate(ASettings: TApiSettings; const AText: string; const AFromLanguage: string;
  const AToLanguage: string): string;
var
  LBody: TStringStream;
  LClient: THTTPClient;
  LContent: string;
  LResponse: IHTTPResponse;
  LUrl: string;
  LWatch: TStopwatch;
begin
  if not IsConfigured(ASettings) then
    raise ETranslationNotConfigured.Create('Translation service is not configured');
  LUrl    := BuildUrl(ASettings, AFromLanguage, AToLanguage);
  LWatch  := TStopwatch.StartNew;
  LClient := THTTPClient.Create;
  try
    LClient.ConnectionTimeout := C_CONNECT_TIMEOUT_MS;
    LClient.ResponseTimeout   := ASettings.TranslateTimeoutSeconds * C_MS_PER_SECOND;
    LClient.ContentType       := C_CONTENT_TYPE;
    LClient.CustomHeaders[C_HEADER_KEY] := Trim(ASettings.TranslateKey);
    if Trim(ASettings.TranslateRegion) <> '' then
      LClient.CustomHeaders[C_HEADER_REGION] := Trim(ASettings.TranslateRegion);
    LBody := TStringStream.Create(BuildBody(AText), TEncoding.UTF8);
    try
      try
        LResponse := LClient.Post(LUrl, LBody);
      except
        on E: Exception do
          raise ETranslationFailed.CreateFmt('Translator request failed (%s -> %s, %d ms): %s: %s',
            [AFromLanguage, AToLanguage, LWatch.ElapsedMilliseconds, E.ClassName, E.Message]);
      end;
    finally
      LBody.Free;
    end;
    LContent := LResponse.ContentAsString(TEncoding.UTF8);
    if LResponse.StatusCode <> C_HTTP_OK then
      raise ETranslationFailed.CreateFmt('Translator returned HTTP %d (%s -> %s, request %s): %s',
        [LResponse.StatusCode, AFromLanguage, AToLanguage, LResponse.HeaderValue[C_HEADER_REQUEST_ID],
        ReadError(LContent)]);
    Result := ReadTranslation(LContent);
    TApiLog.Debug(Format('Translate %s -> %s: %d chars, %d ms',
      [AFromLanguage, AToLanguage, Length(AText), LWatch.ElapsedMilliseconds]));
  finally
    // Yanıt nesnesi istemciden önce bırakılır.
    LResponse := nil;
    LClient.Free;
  end;
end;

end.
