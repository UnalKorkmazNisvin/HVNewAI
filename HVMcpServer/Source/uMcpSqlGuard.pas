unit uMcpSqlGuard;

interface

type
  /// MCP üzerinden gelen SQL metninin salt okunur olduğunu denetler. İkinci savunma hattıdır; asıl
  /// güvence veritabanı login'inin yalnızca SELECT yetkisine sahip olmasıdır.
  /// İzin verilen: tek bir ifade, SELECT ya da WITH ile başlar. Reddedilen: birden çok ifade (;),
  /// açıklama (-- ve /* */), veri ya da şema değiştiren, yordam çalıştıran ve sunucu dışına çıkan
  /// anahtar sözcükler. Metin sabitlerinin ('...') ve köşeli / çift tırnaklı adların ([...], "...")
  /// içi anahtar sözcük sayılmaz: WHERE [Request] = 'CREATE' geçerlidir.
  TSqlGuard = class
  strict private
    class function IsForbidden(const AWord: string): Boolean; static;
  public
    /// False dönerse AReason reddetme nedenidir (İngilizce; MCP istemcisine iletilir).
    class function IsReadOnly(const ASql: string; out AReason: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

const
  C_FIRST_WORDS: array[0..1] of string = ('SELECT', 'WITH');
  C_FORBIDDEN: array[0..26] of string = (
    'INSERT', 'UPDATE', 'DELETE', 'MERGE', 'INTO', 'EXEC', 'EXECUTE', 'DROP', 'ALTER', 'CREATE', 'TRUNCATE',
    'GRANT', 'DENY', 'REVOKE', 'OPENROWSET', 'OPENQUERY', 'OPENDATASOURCE', 'BACKUP', 'RESTORE', 'SHUTDOWN',
    'DBCC', 'KILL', 'USE', 'WAITFOR', 'BULK', 'RECONFIGURE', 'SET');
  // Sistem yordamları (sp_..., xp_...) adla çağrılabilir.
  C_FORBIDDEN_PREFIXES: array[0..1] of string = ('SP_', 'XP_');

  C_QUOTE         = '''';
  C_DOUBLE_QUOTE  = '"';
  C_BRACKET_OPEN  = '[';
  C_BRACKET_CLOSE = ']';
  C_SEMICOLON     = ';';
  C_NO_CLOSER     = #0;

class function TSqlGuard.IsForbidden(const AWord: string): Boolean;
var
  LItem: string;
begin
  Result := False;
  for LItem in C_FORBIDDEN do
    Result := Result or (AWord = LItem);
  for LItem in C_FORBIDDEN_PREFIXES do
    Result := Result or AWord.StartsWith(LItem);
end;

class function TSqlGuard.IsReadOnly(const ASql: string; out AReason: string): Boolean;
var
  LChar: Char;
  LCloser: Char;
  LFirst: string;
  LIndex: Integer;
  LItem: string;
  LSql: string;
  LStart: Integer;
  LWord: string;
begin
  AReason := '';
  LSql    := Trim(ASql);
  // Sondaki tek noktalı virgül ifadenin sonudur; kaldırılır.
  if LSql.EndsWith(C_SEMICOLON) then
    LSql := Trim(LSql.Substring(0, Length(LSql) - 1));
  if LSql = '' then
    AReason := 'The query is empty.'
  else if LSql.Contains('--') or LSql.Contains('/*') then
    AReason := 'Comments are not allowed in the query.';
  LFirst  := '';
  LCloser := C_NO_CLOSER;
  LIndex  := 1;
  while (AReason = '') and (LIndex <= Length(LSql)) do
  begin
    LChar := LSql[LIndex];
    if LCloser <> C_NO_CLOSER then
    begin
      // Metin sabitinin ya da tırnaklı adın içi: kapatan karaktere kadar atlanır. ('' kaçışı iki ayrı
      // sabit gibi okunur; sonuç değişmez.)
      if LChar = LCloser then
        LCloser := C_NO_CLOSER;
      Inc(LIndex);
    end
    else if LChar = C_QUOTE then
    begin
      LCloser := C_QUOTE;
      Inc(LIndex);
    end
    else if LChar = C_DOUBLE_QUOTE then
    begin
      LCloser := C_DOUBLE_QUOTE;
      Inc(LIndex);
    end
    else if LChar = C_BRACKET_OPEN then
    begin
      LCloser := C_BRACKET_CLOSE;
      Inc(LIndex);
    end
    else if LChar = C_SEMICOLON then
      AReason := 'Only a single statement is allowed.'
    else if CharInSet(LChar, ['A'..'Z', 'a'..'z', '_', '@', '#']) then
    begin
      LStart := LIndex;
      while (LIndex <= Length(LSql)) and CharInSet(LSql[LIndex], ['A'..'Z', 'a'..'z', '0'..'9', '_', '@', '#', '$']) do
        Inc(LIndex);
      // UpperCase yalnızca ASCII harfleri büyütür; Türkçe yerel ayarda 'i' -> 'İ' olmaz.
      LWord := UpperCase(Copy(LSql, LStart, LIndex - LStart));
      if LFirst = '' then
        LFirst := LWord;
      if IsForbidden(LWord) then
        AReason := Format('The keyword %s is not allowed; only SELECT queries can be run.', [LWord]);
    end
    else
      Inc(LIndex);
  end;
  if (AReason = '') and (LCloser <> C_NO_CLOSER) then
    AReason := 'The query has an unterminated string or quoted name.';
  if AReason = '' then
  begin
    Result := False;
    for LItem in C_FIRST_WORDS do
      Result := Result or (LFirst = LItem);
    if not Result then
      AReason := 'The query must start with SELECT or WITH.';
  end
  else
    Result := False;
end;

end.
