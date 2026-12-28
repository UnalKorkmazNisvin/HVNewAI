unit uApiPasswordPolicy;

interface

uses
  System.JSON;

const
  C_MAX_PASSWORD_LENGTH = 1024;

type
  /// Yeni parolanın kuralları. Kullanıcının ya da otelin yerine geçen parolalar (adı, "otel2026", "123456...") girişte
  /// denenen ilk değerlerdir; uzunluk kuralını geçseler de kabul edilmez.
  TApiPasswordPolicy = class
  strict private
    /// Küçük harf, Türkçe harfler ve harf yerine yazılan rakamlar düzleştirilir: 'Şİfr3' -> 'sifre'
    class function Fold(const AText: string; AIsLeet: Boolean): string; static;
    class function Remove(const AText: string; const AWords: TArray<string>): string; static;
    /// Ardışık ya da yinelenen üç ve daha uzun dizileri siler: 'abc', '321', 'aaa'
    class function RemoveRuns(const AText: string): string; static;
    class function DistinctCount(const AText: string): Integer; static;
    class function NameParts(const ANames: TArray<string>): TArray<string>; static;
    class function IsWeak(const AFolded: string; const ANames: TArray<string>): Boolean; static;
  public
    /// Parola uygunsa boş, değilse kullanıcıya gösterilecek metin. ANames: ad, giriş adı, e-posta, firma adı.
    class function Problem(const APassword: string; AMinLength: Integer; AMaxLength: Integer;
      const ANames: TArray<string>): string; static;
    /// Kullanıcı kaydındaki adlar (users): yöneticinin verdiği parola bunlardan oluşamaz.
    class function UserNames(AUser: TJSONObject): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils;

const
  C_MIN_LEFT     = 6;
  C_MIN_DISTINCT = 5;
  C_MIN_NAME     = 4;
  C_MSG_LENGTH   = 'The new password must be at least %d and at most %d characters long';
  C_MSG_WEAK     = 'The new password is too easy to guess; do not use names, common words or number sequences';
  C_COMMON: array[0..46] of string = ('password', 'passwort', 'parola', 'sifre', 'welcome', 'hosgeldin', 'merhaba',
    'administrator', 'admin', 'qwertyuiop', 'qwertz', 'qwerty', 'asdfgh', 'zxcvbn', 'letmein', 'iloveyou',
    'monkey', 'dragon', 'sunshine', 'princess', 'football', 'baseball', 'galatasaray', 'fenerbahce', 'besiktas',
    'trabzonspor', 'turkiye', 'antalya', 'istanbul', 'alanya', 'belek', 'kemer', 'bodrum', 'marmaris',
    'happyverse', 'happy', 'reservation', 'rezervasyon', 'booking', 'resort', 'hotels', 'hotel', 'otel', 'summer',
    'winter', 'secret', 'changeme');

class function TApiPasswordPolicy.Fold(const AText: string; AIsLeet: Boolean): string;
const
  C_FROM: string = 'ıİşŞğĞüÜöÖçÇ';
  C_TO: string = 'iissgguuoocc';
  C_LEET_FROM: string = '013457@$!';
  C_LEET_TO: string = 'oleastasi';
var
  LIndex: Integer;
begin
  Result := AText;
  for LIndex := 1 to Length(C_FROM) do
    Result := Result.Replace(C_FROM[LIndex], C_TO[LIndex]);
  Result := LowerCase(Result);
  if AIsLeet then
  begin
    for LIndex := 1 to Length(C_LEET_FROM) do
      Result := Result.Replace(C_LEET_FROM[LIndex], C_LEET_TO[LIndex]);
  end;
end;

class function TApiPasswordPolicy.Remove(const AText: string; const AWords: TArray<string>): string;
var
  LWord: string;
begin
  Result := AText;
  for LWord in AWords do
    Result := Result.Replace(LWord, '');
end;

class function TApiPasswordPolicy.RemoveRuns(const AText: string): string;
var
  LLength: Integer;
  LNext: Integer;
  LStart: Integer;
  LStep: Integer;
begin
  Result := '';
  LStart := 1;
  while LStart <= Length(AText) do
  begin
    LLength := 1;
    if LStart < Length(AText) then
    begin
      LStep := Ord(AText[LStart + 1]) - Ord(AText[LStart]);
      LNext := LStart + 1;
      while (Abs(LStep) <= 1) and (LNext <= Length(AText)) and (Ord(AText[LNext]) - Ord(AText[LNext - 1]) = LStep) do
      begin
        Inc(LLength);
        Inc(LNext);
      end;
    end;
    if LLength < 3 then
    begin
      LLength := 1;
      Result  := Result + AText[LStart];
    end;
    Inc(LStart, LLength);
  end;
end;

class function TApiPasswordPolicy.DistinctCount(const AText: string): Integer;
var
  LChar: Char;
  LSeen: string;
begin
  LSeen := '';
  for LChar in AText do
  begin
    if Pos(LChar, LSeen) = 0 then
      LSeen := LSeen + LChar;
  end;
  Result := Length(LSeen);
end;

class function TApiPasswordPolicy.NameParts(const ANames: TArray<string>): TArray<string>;
var
  LName: string;
  LPart: string;
begin
  Result := nil;
  for LName in ANames do
  begin
    for LPart in LName.Split([' ', '@', '.', '-', '_', '+', ',', #39, '"', '(', ')', '/', '&']) do
    begin
      if Length(LPart) >= C_MIN_NAME then
        Result := Result + [LPart];
    end;
  end;
end;

class function TApiPasswordPolicy.IsWeak(const AFolded: string; const ANames: TArray<string>): Boolean;
var
  LCommon: TArray<string>;
  LLeft: string;
  LWord: string;
begin
  LCommon := nil;
  for LWord in C_COMMON do
    LCommon := LCommon + [LWord];
  LLeft  := RemoveRuns(Remove(Remove(AFolded, ANames), LCommon));
  Result := (Length(LLeft) < C_MIN_LEFT) or (DistinctCount(LLeft) < C_MIN_DISTINCT);
end;

class function TApiPasswordPolicy.Problem(const APassword: string; AMinLength: Integer; AMaxLength: Integer;
  const ANames: TArray<string>): string;
var
  LIndex: Integer;
  LLeet: TArray<string>;
  LPlain: TArray<string>;
begin
  if (Length(APassword) < AMinLength) or (Length(APassword) > AMaxLength) then
    Exit(Format(C_MSG_LENGTH, [AMinLength, AMaxLength]));
  LPlain := NameParts(ANames);
  LLeet  := Copy(LPlain);
  for LIndex := 0 to High(LPlain) do
  begin
    LPlain[LIndex] := Fold(LPlain[LIndex], False);
    LLeet[LIndex]  := Fold(LLeet[LIndex], True);
  end;
  Result := '';
  if IsWeak(Fold(APassword, False), LPlain) or IsWeak(Fold(APassword, True), LLeet) then
    Result := C_MSG_WEAK;
end;

class function TApiPasswordPolicy.UserNames(AUser: TJSONObject): TArray<string>;
const
  C_FIELDS: array[0..4] of string = ('LoginName', 'FirstName', 'LastName', 'FullName', 'EmailAddress');
var
  LField: string;
begin
  Result := nil;
  for LField in C_FIELDS do
    Result := Result + [AUser.GetValue<string>(LField, '')];
end;

end.
