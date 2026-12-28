unit uPortalMail;

interface

type
  /// Portalın parola bağlantısı maili. Metin buradadır (SMTP2GO şablonu yoktur); gönderim uBookingMailer iledir.
  /// Gövde anahtarı ve tek kullanımlık bağlantıyı taşır: loglanmaz.
  TPortalMail = class
  public
    /// Anahtar adresin '#' sonrasındadır: sunucuya ve vekil loglarına gitmez, bağlantıyı açan mail tarayıcıları onu
    /// kullanamaz.
    class function LinkOf(const APortalUrl: string; const AToken: string): string; static;
    /// ALanguage: 'TR' ise Türkçe, değilse İngilizce. ACompany konunun başına ve metnin sonuna yazılır; boş olabilir.
    class function RequestBody(const AKey: string; const ASender: string; const AMailTo: string;
      const ALink: string; const ACompany: string; const ALanguage: string; ALifetimeMinutes: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.NetEncoding;

const
  C_ROUTE       = '#/password/';
  C_LANGUAGE_TR = 'TR';
  C_SUBJECT_EN  = 'Set your hotel portal password';
  C_SUBJECT_TR  = 'Otel portalı parolanızı belirleyin';
  C_TEXT_EN     = 'Hello,'#13#10#13#10'Use this link to set the password of your hotel portal account:'#13#10'%s'#13#10
    + #13#10'The link works once and expires in %d minutes. If you did not ask for it, ignore this e-mail; your'
    + ' password stays as it is.'#13#10;
  C_TEXT_TR     = 'Merhaba,'#13#10#13#10'Otel portalı hesabınızın parolasını bu bağlantıyla belirleyin:'#13#10'%s'
    + #13#10#13#10'Bağlantı bir kez kullanılır ve %d dakika geçerlidir. Bu isteği siz yapmadıysanız bu e-postayı'
    + ' dikkate almayın; parolanız değişmez.'#13#10;
  C_HTML_EN     = '<p>Hello,</p><p>Use this link to set the password of your hotel portal account:</p>'
    + '<p><a href="%s">Set the password</a></p><p>The link works once and expires in %d minutes. If you did not ask'
    + ' for it, ignore this e-mail; your password stays as it is.</p>';
  C_HTML_TR     = '<p>Merhaba,</p><p>Otel portalı hesabınızın parolasını bu bağlantıyla belirleyin:</p>'
    + '<p><a href="%s">Parolayı belirle</a></p><p>Bağlantı bir kez kullanılır ve %d dakika geçerlidir. Bu isteği siz'
    + ' yapmadıysanız bu e-postayı dikkate almayın; parolanız değişmez.</p>';

class function TPortalMail.LinkOf(const APortalUrl: string; const AToken: string): string;
begin
  Result := Trim(APortalUrl);
  if not Result.EndsWith('/') and not Result.EndsWith('.html', True) then
    Result := Result + '/';
  Result := Result + C_ROUTE + AToken;
end;

class function TPortalMail.RequestBody(const AKey: string; const ASender: string; const AMailTo: string;
  const ALink: string; const ACompany: string; const ALanguage: string; ALifetimeMinutes: Integer): string;
var
  LBody: TJSONObject;
  LCompany: string;
  LHtml: string;
  LSubject: string;
  LText: string;
  LTo: TJSONArray;
begin
  if SameText(ALanguage, C_LANGUAGE_TR) then
  begin
    LSubject := C_SUBJECT_TR;
    LText    := C_TEXT_TR;
    LHtml    := C_HTML_TR;
  end
  else
  begin
    LSubject := C_SUBJECT_EN;
    LText    := C_TEXT_EN;
    LHtml    := C_HTML_EN;
  end;
  LText    := Format(LText, [ALink, ALifetimeMinutes]);
  LHtml    := Format(LHtml, [TNetEncoding.HTML.Encode(ALink), ALifetimeMinutes]);
  LCompany := Trim(ACompany);
  if LCompany <> '' then
  begin
    LSubject := LCompany + ' - ' + LSubject;
    LText    := LText + #13#10 + LCompany + #13#10;
    LHtml    := LHtml + '<p>' + TNetEncoding.HTML.Encode(LCompany) + '</p>';
  end;
  LBody := TJSONObject.Create;
  try
    LBody.AddPair('api_key', Trim(AKey));
    LBody.AddPair('sender', Trim(ASender));
    LTo := TJSONArray.Create;
    LBody.AddPair('to', LTo);
    LTo.Add(AMailTo);
    LBody.AddPair('subject', LSubject);
    LBody.AddPair('text_body', LText);
    LBody.AddPair('html_body', LHtml);
    Result := LBody.ToJSON;
  finally
    LBody.Free;
  end;
end;

end.
