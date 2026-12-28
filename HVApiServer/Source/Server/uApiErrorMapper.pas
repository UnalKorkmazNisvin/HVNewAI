unit uApiErrorMapper;

interface

uses
  XData.Module.Events;

type
  /// Veritabanı hatalarını HTTP yanıtına çevirir (XData OnModuleException).
  /// Saklı yordamlar iş hatalarını [system].[RaiseError] ile bildirir:
  ///   hata numarası = 50000 + HTTP durumu, mesaj = '<CaptionID>|<İngilizce metin>'
  /// Bu aralıktaki hata istemciye {"error":{"code":"<CaptionID>","message":"<metin>"}} olarak gider;
  /// istemci CaptionID ile mesajı kullanıcının dilinde gösterir. Diğer tüm veritabanı hataları
  /// loglanır ve istemciye ayrıntı vermeyen HTTP 500 döner (SQL metni ve nesne adları sızmaz). Yordam ya da tablo
  /// yoksa (bir script çalıştırılmamıştır) kod 'DatabaseOutdated' olur ve ileti bunu söyler.
  /// Kural: Sql\000_raise_error.sql
  TApiErrorMapper = class
  public
    class procedure Handle(AArgs: TModuleExceptionArgs); static;
    /// SQL hatası, sunucunun aradığı yordam ya da tablonun veritabanında olmadığını mı söylüyor?
    class function IsMissingObject(ASqlError: Integer): Boolean; static;
    /// RaiseError mesajını CaptionID ve metne ayırır (birim testi: HVTests\Source\Api\TestApiErrorMapper.pas).
    class procedure SplitMessage(const AMessage: string; out ACaptionID: string; out AText: string); static;
  end;

implementation

uses
  System.SysUtils,
  FireDAC.Stan.Error,
  uApiLog;

const
  C_SQL_ERROR_BASE  = 50000;
  C_SQL_HTTP_FIRST  = 50400;
  C_SQL_HTTP_LAST   = 50499;
  C_SQL_NO_OBJECT     = 208;    // Invalid object name
  C_SQL_NO_PROCEDURE  = 2812;   // Could not find stored procedure
  C_HTTP_SERVER_ERROR = 500;

  C_MESSAGE_SEPARATOR  = '|';
  C_NO_CAPTION         = '0';
  C_CODE_DATABASE      = 'DatabaseError';
  C_CODE_OUTDATED      = 'DatabaseOutdated';   // istemci bu kodu tanır (uApiClient)
  C_REFERENCE_LENGTH   = 8;

class function TApiErrorMapper.IsMissingObject(ASqlError: Integer): Boolean;
begin
  Result := (ASqlError = C_SQL_NO_PROCEDURE) or (ASqlError = C_SQL_NO_OBJECT);
end;

// Mesaj sürücü önekiyle gelebilir: '[FireDAC][Phys][ODBC]...[SQL Server]10512|Metin'.
// Ayırıcıdan hemen önceki rakamlar CaptionID, sonrası metindir. Ayırıcı yoksa (yordam kuralı
// kullanmadan THROW etmişse) CaptionID 0 sayılır ve önek atılarak metnin tamamı alınır.
class procedure TApiErrorMapper.SplitMessage(const AMessage: string; out ACaptionID: string; out AText: string);
var
  LSeparator: Integer;
  LStart: Integer;
begin
  ACaptionID := '';
  LSeparator := Pos(C_MESSAGE_SEPARATOR, AMessage);
  if LSeparator > 0 then
  begin
    LStart := LSeparator;
    while (LStart > 1) and CharInSet(AMessage[LStart - 1], ['0'..'9']) do
      Dec(LStart);
    ACaptionID := Copy(AMessage, LStart, LSeparator - LStart);
    AText      := Copy(AMessage, LSeparator + 1, MaxInt);
  end
  else
    AText := Copy(AMessage, LastDelimiter(']', AMessage) + 1, MaxInt);
  if ACaptionID = '' then
    ACaptionID := C_NO_CAPTION;
  AText := Trim(AText);
end;

// İstek kimliği varsa (uApiRequestLog) referans odur: istemcinin gördüğü numara logdaki [rid:...] ile aynıdır.
function NewReference: string;
begin
  Result := TApiLog.RequestID;
  if Result = '' then
    Result := Copy(StringReplace(TGUID.NewGuid.ToString, '-', '', [rfReplaceAll]), 2, C_REFERENCE_LENGTH);
end;

class procedure TApiErrorMapper.Handle(AArgs: TModuleExceptionArgs);
var
  LCaptionID: string;
  LDbError: EFDDBEngineException;
  LReference: string;
  LText: string;
begin
  if not (AArgs.Exception is EFDDBEngineException) then
    Exit;
  LDbError := EFDDBEngineException(AArgs.Exception);
  if (LDbError.ErrorCode >= C_SQL_HTTP_FIRST) and (LDbError.ErrorCode <= C_SQL_HTTP_LAST) then
  begin
    SplitMessage(LDbError.Message, LCaptionID, LText);
    AArgs.StatusCode   := LDbError.ErrorCode - C_SQL_ERROR_BASE;
    AArgs.ErrorCode    := LCaptionID;
    AArgs.ErrorMessage := LText;
    TApiLog.Info(Format('Business error %d (caption %s): %s', [AArgs.StatusCode, LCaptionID, LText]));
  end
  else
  begin
    LReference := NewReference;
    TApiLog.Error(Format('Database error [%s] %d: %s', [LReference, LDbError.ErrorCode, LDbError.Message]));
    AArgs.StatusCode   := C_HTTP_SERVER_ERROR;
    AArgs.ErrorCode    := C_CODE_DATABASE;
    AArgs.ErrorMessage := 'Unexpected database error. Reference: ' + LReference;
    if IsMissingObject(LDbError.ErrorCode) then
    begin
      AArgs.ErrorCode    := C_CODE_OUTDATED;
      AArgs.ErrorMessage := 'The server database is not up to date: an SQL script may not have been run. Reference: ' +
        LReference;
    end;
  end;
end;

end.
