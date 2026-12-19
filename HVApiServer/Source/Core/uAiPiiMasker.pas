unit uAiPiiMasker;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  System.RegularExpressions;

type
  /// Yapay zekâ asistanına giden metinlerdeki kişisel verileri modele gitmeden yer tutucuyla değiştirir (İ13, KVKK).
  /// Her soru için ayrı bir nesne kullanılır: aynı değer aynı yer tutucuyu alır ([EMAIL_1], [PHONE_2] ...), modelin
  /// yanıtındaki yer tutucular Unmask ile gerçek değere döner; modelin araç girdisi de araç çalışmadan önce açılır.
  /// Metinde bulunanlar: e-posta, telefon (+ ya da 0 ile başlayan 10-15 rakam), IBAN (mod 97), kart numarası (Luhn),
  /// T.C. kimlik no (algoritma), "pasaport / passport" sözcüğünden sonraki numara.
  /// JSON araç sonuçlarında ayrıca alan adına göre (Email, Phone, Passport, FirstName, Address ...) değerin tamamı
  /// maskelenir. Kişi adları serbest metinde tanınmaz; alan adıyla gelmeyen ad modele gider.
  TAiPiiMasker = class
  strict private
    FCounts: TDictionary<string, Integer>;
    /// TRegEx.Replace'in değerlendiricisi metot göstericisidir (of object); o anki desenin türü ve doğrulaması.
    FPatternKind: string;
    FPatternValidate: TFunc<string, Boolean>;
    FTokens: TDictionary<string, string>;
    FValues: TDictionary<string, string>;
    function Token(const AKind: string; const AValue: string): string;
    function MaskPattern(const AText: string; const APattern: string; const AKind: string;
      AValidate: TFunc<string, Boolean>): string;
    function MaskPassports(const AText: string): string;
    function PatternMatch(const AMatch: TMatch): string;
    function PassportMatch(const AMatch: TMatch): string;
    procedure MaskValue(AValue: TJSONValue);
    class function KindOfField(const AFieldName: string): string; static;
  public
    constructor Create;
    destructor Destroy; override;
    /// Serbest metin (soru, araç hata metni).
    function Mask(const AText: string): string;
    /// Araç sonucu: JSON ise alan adına ve metne göre, değilse metin olarak maskelenir.
    function MaskJson(const AJson: string): string;
    /// Yer tutucuları gerçek değerlere çevirir (modelin yanıtı ve araç girdisi).
    function Unmask(const AText: string): string;
    /// Bu soruda maskelenen farklı değer sayısı.
    function Count: Integer;
    class function IsValidIban(const AText: string): Boolean; static;
    class function IsValidCard(const AText: string): Boolean; static;
    class function IsValidTckn(const AText: string): Boolean; static;
    class function IsPhone(const AText: string): Boolean; static;
  end;

implementation

const
  C_KIND_EMAIL    = 'EMAIL';
  C_KIND_PHONE    = 'PHONE';
  C_KIND_IBAN     = 'IBAN';
  C_KIND_CARD     = 'CARD';
  C_KIND_ID       = 'ID';
  C_KIND_PASSPORT = 'PASSPORT';
  C_KIND_NAME     = 'NAME';
  C_KIND_ADDRESS  = 'ADDRESS';
  C_KIND_TAX      = 'TAXNO';
  C_KIND_BIRTH    = 'BIRTHDATE';

  C_PATTERN_EMAIL = '[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}';
  C_PATTERN_IBAN  = '\b[A-Z]{2}\d{2}(?: ?[A-Z0-9]{4}){2,7}(?: ?[A-Z0-9]{1,4})?\b';
  C_PATTERN_CARD  = '(?<![\d\w])\d(?:[ \-]?\d){12,18}(?![\d\w])';
  C_PATTERN_TCKN  = '(?<![\d\w])[1-9]\d{10}(?![\d\w])';
  C_PATTERN_PHONE = '(?<![\w+])(?:\+|0)[\d][\d \-.()]{8,20}\d(?![\w])';
  C_PATTERN_PASSPORT = '(?i)\b(pasaport|passport)(\s*(?:no|nr|number|numaras.)?\.?\s*[:#]?\s*)([A-Z0-9]{6,9})\b';

  C_PHONE_MIN_DIGITS = 10;
  C_PHONE_MAX_DIGITS = 15;
  C_CARD_MIN_DIGITS  = 13;
  C_CARD_MAX_DIGITS  = 19;
  C_TCKN_LENGTH      = 11;
  C_IBAN_MIN_LENGTH  = 15;
  C_IBAN_MAX_LENGTH  = 34;

  // Alan adında geçen parça -> tür (küçük harf; ilk eşleşen kazanır).
  C_FIELD_KINDS: array[0..17] of array[0..1] of string = (
    ('email', C_KIND_EMAIL), ('mail', C_KIND_EMAIL),
    ('phone', C_KIND_PHONE), ('mobile', C_KIND_PHONE), ('gsm', C_KIND_PHONE), ('fax', C_KIND_PHONE),
    ('passport', C_KIND_PASSPORT), ('tckn', C_KIND_ID), ('identity', C_KIND_ID), ('nationalid', C_KIND_ID),
    ('taxno', C_KIND_TAX), ('birth', C_KIND_BIRTH), ('address', C_KIND_ADDRESS),
    ('firstname', C_KIND_NAME), ('lastname', C_KIND_NAME), ('surname', C_KIND_NAME),
    ('guestname', C_KIND_NAME), ('paxname', C_KIND_NAME));

function DigitsOf(const AText: string): string;
var
  LChar: Char;
begin
  Result := '';
  for LChar in AText do
    if CharInSet(LChar, ['0'..'9']) then
      Result := Result + LChar;
end;

{ TAiPiiMasker }

constructor TAiPiiMasker.Create;
begin
  inherited Create;
  FCounts := TDictionary<string, Integer>.Create;
  FTokens := TDictionary<string, string>.Create;
  FValues := TDictionary<string, string>.Create;
end;

destructor TAiPiiMasker.Destroy;
begin
  FValues.Free;
  FTokens.Free;
  FCounts.Free;
  inherited;
end;

function TAiPiiMasker.Count: Integer;
begin
  Result := FTokens.Count;
end;

function TAiPiiMasker.Token(const AKind: string; const AValue: string): string;
var
  LNumber: Integer;
begin
  if FTokens.TryGetValue(AValue, Result) then
    Exit;
  if not FCounts.TryGetValue(AKind, LNumber) then
    LNumber := 0;
  Inc(LNumber);
  FCounts.AddOrSetValue(AKind, LNumber);
  Result := Format('[%s_%d]', [AKind, LNumber]);
  FTokens.Add(AValue, Result);
  FValues.Add(Result, AValue);
end;

class function TAiPiiMasker.IsPhone(const AText: string): Boolean;
var
  LDigits: Integer;
begin
  LDigits := Length(DigitsOf(AText));
  Result  := (LDigits >= C_PHONE_MIN_DIGITS) and (LDigits <= C_PHONE_MAX_DIGITS);
end;

class function TAiPiiMasker.IsValidCard(const AText: string): Boolean;
var
  LDigit: Integer;
  LDigits: string;
  LDouble: Boolean;
  LIndex: Integer;
  LSum: Integer;
begin
  LDigits := DigitsOf(AText);
  Result  := (Length(LDigits) >= C_CARD_MIN_DIGITS) and (Length(LDigits) <= C_CARD_MAX_DIGITS);
  if not Result then
    Exit;
  LSum    := 0;
  LDouble := False;
  for LIndex := Length(LDigits) downto 1 do
  begin
    LDigit := Ord(LDigits[LIndex]) - Ord('0');
    if LDouble then
    begin
      LDigit := LDigit * 2;
      if LDigit > 9 then
        LDigit := LDigit - 9;
    end;
    LSum    := LSum + LDigit;
    LDouble := not LDouble;
  end;
  Result := LSum mod 10 = 0;
end;

class function TAiPiiMasker.IsValidTckn(const AText: string): Boolean;
var
  LDigits: array[1..11] of Integer;
  LIndex: Integer;
  LOdd: Integer;
  LEven: Integer;
  LTotal: Integer;
begin
  Result := (Length(AText) = C_TCKN_LENGTH) and (AText[1] <> '0') and (DigitsOf(AText) = AText);
  if not Result then
    Exit;
  for LIndex := 1 to C_TCKN_LENGTH do
    LDigits[LIndex] := Ord(AText[LIndex]) - Ord('0');
  LOdd   := LDigits[1] + LDigits[3] + LDigits[5] + LDigits[7] + LDigits[9];
  LEven  := LDigits[2] + LDigits[4] + LDigits[6] + LDigits[8];
  LTotal := 0;
  for LIndex := 1 to 10 do
    LTotal := LTotal + LDigits[LIndex];
  Result := ((((LOdd * 7) - LEven) mod 10 + 10) mod 10 = LDigits[10]) and (LTotal mod 10 = LDigits[11]);
end;

// ISO 13616: ilk dört karakter sona alınır, harfler sayıya (A=10) çevrilir; sayının 97'ye bölümünden kalan 1.
class function TAiPiiMasker.IsValidIban(const AText: string): Boolean;
var
  LChar: Char;
  LCompact: string;
  LRemainder: Integer;
  LValue: Integer;
begin
  LCompact := StringReplace(UpperCase(AText), ' ', '', [rfReplaceAll]);
  Result   := (Length(LCompact) >= C_IBAN_MIN_LENGTH) and (Length(LCompact) <= C_IBAN_MAX_LENGTH);
  if not Result then
    Exit;
  LCompact   := Copy(LCompact, 5, MaxInt) + Copy(LCompact, 1, 4);
  LRemainder := 0;
  for LChar in LCompact do
  begin
    if CharInSet(LChar, ['0'..'9']) then
      LRemainder := (LRemainder * 10 + Ord(LChar) - Ord('0')) mod 97
    else if CharInSet(LChar, ['A'..'Z']) then
    begin
      LValue     := Ord(LChar) - Ord('A') + 10;
      LRemainder := (LRemainder * 100 + LValue) mod 97;
    end
    else
      Exit(False);
  end;
  Result := LRemainder = 1;
end;

function TAiPiiMasker.PatternMatch(const AMatch: TMatch): string;
begin
  if Assigned(FPatternValidate) and not FPatternValidate(AMatch.Value) then
    Result := AMatch.Value
  else
    Result := Token(FPatternKind, AMatch.Value);
end;

function TAiPiiMasker.MaskPattern(const AText: string; const APattern: string; const AKind: string;
  AValidate: TFunc<string, Boolean>): string;
begin
  FPatternKind     := AKind;
  FPatternValidate := AValidate;
  try
    Result := TRegEx.Replace(AText, APattern, PatternMatch);
  finally
    FPatternValidate := nil;
  end;
end;

function TAiPiiMasker.PassportMatch(const AMatch: TMatch): string;
begin
  if DigitsOf(AMatch.Groups[3].Value) = '' then
    Result := AMatch.Value
  else
    Result := AMatch.Groups[1].Value + AMatch.Groups[2].Value + Token(C_KIND_PASSPORT, AMatch.Groups[3].Value);
end;

function TAiPiiMasker.MaskPassports(const AText: string): string;
begin
  // Numara harf ve rakamdan oluşur; tek başına (bağlamsız) tanınamaz, yalnızca "pasaport" sözcüğünden sonra.
  Result := TRegEx.Replace(AText, C_PATTERN_PASSPORT, PassportMatch);
end;

function TAiPiiMasker.Mask(const AText: string): string;
begin
  Result := MaskPattern(AText, C_PATTERN_EMAIL, C_KIND_EMAIL, nil);
  Result := MaskPattern(Result, C_PATTERN_IBAN, C_KIND_IBAN,
    function(AValue: string): Boolean
    begin
      Result := IsValidIban(AValue);
    end);
  Result := MaskPattern(Result, C_PATTERN_CARD, C_KIND_CARD,
    function(AValue: string): Boolean
    begin
      Result := IsValidCard(AValue);
    end);
  Result := MaskPattern(Result, C_PATTERN_TCKN, C_KIND_ID,
    function(AValue: string): Boolean
    begin
      Result := IsValidTckn(AValue);
    end);
  Result := MaskPassports(Result);
  Result := MaskPattern(Result, C_PATTERN_PHONE, C_KIND_PHONE,
    function(AValue: string): Boolean
    begin
      Result := IsPhone(AValue);
    end);
end;

class function TAiPiiMasker.KindOfField(const AFieldName: string): string;
var
  LIndex: Integer;
  LName: string;
begin
  Result := '';
  LName  := LowerCase(AFieldName);
  for LIndex := Low(C_FIELD_KINDS) to High(C_FIELD_KINDS) do
    if (Result = '') and LName.Contains(C_FIELD_KINDS[LIndex][0]) then
      Result := C_FIELD_KINDS[LIndex][1];
end;

// Nesne ve dizilerde dolaşır: hassas adlı alanın metin değeri tümüyle, diğer metinler desenle maskelenir.
procedure TAiPiiMasker.MaskValue(AValue: TJSONValue);
var
  LElement: TJSONValue;
  LKind: string;
  LPair: TJSONPair;
begin
  if AValue is TJSONObject then
  begin
    for LPair in TJSONObject(AValue) do
    begin
      LKind := KindOfField(LPair.JsonString.Value);
      if (LKind <> '') and (LPair.JsonValue is TJSONString) and (LPair.JsonValue.Value <> '') then
        LPair.JsonValue := TJSONString.Create(Token(LKind, LPair.JsonValue.Value))
      else if (LPair.JsonValue is TJSONString) and not (LPair.JsonValue is TJSONNumber) then
        LPair.JsonValue := TJSONString.Create(Mask(LPair.JsonValue.Value))
      else
        MaskValue(LPair.JsonValue);
    end;
  end
  else if AValue is TJSONArray then
  begin
    for LElement in TJSONArray(AValue) do
      MaskValue(LElement);
  end;
end;

function TAiPiiMasker.MaskJson(const AJson: string): string;
var
  LJson: TJSONValue;
begin
  LJson := TJSONObject.ParseJSONValue(AJson);
  try
    if (LJson is TJSONObject) or (LJson is TJSONArray) then
    begin
      MaskValue(LJson);
      Result := LJson.ToJSON;
    end
    else
      Result := Mask(AJson);
  finally
    LJson.Free;
  end;
end;

function TAiPiiMasker.Unmask(const AText: string): string;
var
  LPair: TPair<string, string>;
begin
  Result := AText;
  for LPair in FValues do
    Result := StringReplace(Result, LPair.Key, LPair.Value, [rfReplaceAll]);
end;

end.
