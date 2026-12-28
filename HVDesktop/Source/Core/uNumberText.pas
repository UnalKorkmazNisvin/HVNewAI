unit uNumberText;

interface

type
  /// Kullanıcının yazdığı ondalıklı sayı. Ondalık ayırıcı nokta da virgül de olabilir; binlik ayırıcı yalnızca anlamı
  /// kesinse okunur: 1.234,50 ve 1.234.567. Tek ayırıcıdan sonra tam üç rakam varsa (1.500) sayı bin beş yüz de bir
  /// buçuk da olabilir: okunmaz, hangisi olduğu sorulur. 0.125 ve 1500.250 böyle değildir.
  TNumberText = class
  strict private
    class function IsDigits(const AText: string): Boolean; static;
    class function IsGrouped(const AText: string; ASeparator: Char): Boolean; static;
    class function Unsigned(const AText: string; out ASign: string): string; static;
  public
    class function TryParse(const AText: string; out AValue: Double): Boolean; static;
    class function IsAmbiguous(const AText: string): Boolean; static;
    /// Kutuda gösterilecek metin: ANumber sunucu biçimindedir (nokta). 1.125, geri okunabilsin diye 1.1250 yazılır.
    class function EntryText(const ANumber: string): string; static;
    /// Okunamayan metnin hatası: iki türlü okunabiliyorsa nasıl yazılacağı, değilse ADefault.
    class function ErrorText(const AText: string; const ADefault: string): string; static;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  uLocalizer;

const
  C_DECIMAL_POINT = '.';
  C_DECIMAL_COMMA = ',';
  C_SEPARATORS    = '.,';
  C_GROUP_LENGTH  = 3;
  C_NO_GROUP      = #0;

// Boş metin de rakamdan oluşur sayılır.
class function TNumberText.IsDigits(const AText: string): Boolean;
var
  LChar: Char;
begin
  Result := True;
  for LChar in AText do
    Result := Result and CharInSet(LChar, ['0'..'9']);
end;

// İlk grup 1 - 3, sonrakiler tam 3 rakamdır.
class function TNumberText.IsGrouped(const AText: string; ASeparator: Char): Boolean;
var
  LIndex: Integer;
  LParts: TArray<string>;
begin
  LParts := AText.Split([ASeparator]);
  Result := (Length(LParts) > 0) and InRange(Length(LParts[0]), 1, C_GROUP_LENGTH);
  for LIndex := 1 to High(LParts) do
    Result := Result and (Length(LParts[LIndex]) = C_GROUP_LENGTH);
end;

class function TNumberText.Unsigned(const AText: string; out ASign: string): string;
begin
  ASign  := '';
  Result := Trim(AText);
  if (Result <> '') and CharInSet(Result[1], ['-', '+']) then
  begin
    if Result[1] = '-' then
      ASign := '-';
    Result := Copy(Result, 2, MaxInt);
  end;
end;

class function TNumberText.IsAmbiguous(const AText: string): Boolean;
var
  LAt: Integer;
  LSign: string;
  LText: string;
begin
  LText  := Unsigned(AText, LSign);
  LAt    := LastDelimiter(C_SEPARATORS, LText);
  Result := InRange(LAt - 1, 1, C_GROUP_LENGTH) and (Length(LText) - LAt = C_GROUP_LENGTH) and (LText[1] <> '0') and
    IsDigits(Copy(LText, 1, LAt - 1)) and IsDigits(Copy(LText, LAt + 1, MaxInt));
end;

class function TNumberText.TryParse(const AText: string; out AValue: Double): Boolean;
var
  LComma: Integer;
  LDecimalAt: Integer;
  LFraction: string;
  LGroup: Char;
  LPoint: Integer;
  LSign: string;
  LText: string;
  LWhole: string;
begin
  AValue     := 0;
  LText      := Unsigned(AText, LSign);
  LPoint     := LastDelimiter(C_DECIMAL_POINT, LText);
  LComma     := LastDelimiter(C_DECIMAL_COMMA, LText);
  LDecimalAt := Max(LPoint, LComma);
  LGroup     := C_NO_GROUP;
  if (LPoint > 0) and (LComma > 0) then
  begin
    // İkisi de varsa sondaki ondalık, öteki binlik ayırıcıdır.
    LGroup := C_DECIMAL_POINT;
    if LPoint > LComma then
      LGroup := C_DECIMAL_COMMA;
  end
  else if (LDecimalAt > 0) and (Pos(LText[LDecimalAt], LText) <> LDecimalAt) then
  begin
    // Aynı ayırıcı birden çoksa hepsi binliktir.
    LGroup     := LText[LDecimalAt];
    LDecimalAt := 0;
  end;
  LWhole    := LText;
  LFraction := '';
  if LDecimalAt > 0 then
  begin
    LWhole    := Copy(LText, 1, LDecimalAt - 1);
    LFraction := Copy(LText, LDecimalAt + 1, MaxInt);
  end;
  Result := not IsAmbiguous(LText) and ((LGroup = C_NO_GROUP) or IsGrouped(LWhole, LGroup));
  if LGroup <> C_NO_GROUP then
    LWhole := StringReplace(LWhole, LGroup, '', [rfReplaceAll]);
  Result := Result and (LWhole + LFraction <> '') and IsDigits(LWhole) and IsDigits(LFraction) and
    TryStrToFloat(Format('%s0%s.%s0', [LSign, LWhole, LFraction]), AValue, TFormatSettings.Invariant);
end;

class function TNumberText.EntryText(const ANumber: string): string;
begin
  Result := ANumber;
  if IsAmbiguous(ANumber) then
    Result := ANumber + '0';
end;

class function TNumberText.ErrorText(const AText: string; const ADefault: string): string;
var
  LText: string;
  LWhole: string;
begin
  Result := ADefault;
  if IsAmbiguous(AText) then
  begin
    LText  := Trim(AText);
    LWhole := StringReplace(StringReplace(LText, C_DECIMAL_POINT, '', []), C_DECIMAL_COMMA, '', []);
    Result := Format(TLocalizer.Text('Fields.Ambiguous', '"%s" can be read in two ways. Write %s or %s.'),
      [LText, LWhole, LText + '0']);
  end;
end;

end.
