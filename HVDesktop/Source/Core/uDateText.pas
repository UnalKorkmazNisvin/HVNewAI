unit uDateText;

interface

type
  /// Tarihlerin ekrandaki metni: her yerde bilgisayarın (Windows bölge ayarı) kısa tarih biçimi. Sunucuya giden metin
  /// yyyy-mm-dd kalır; bu sınıf yalnızca gösterim içindir.
  TDateText = class
  public
    /// Baştan sona "yyyy-mm-dd" ya da "yyyy-mm-dd hh:nn[:ss]" (araya T de girebilir) olan metni bilgisayarın biçimiyle
    /// verir; başka metin olduğu gibi döner.
    class function Show(const AText: string): string; static;
    /// Tarih ve dakikaya kadar saat.
    class function DayAndTime(ADate: TDateTime): string; static;
  end;

implementation

uses
  System.SysUtils;

const
  C_DATE_LENGTH      = 10;   // yyyy-mm-dd
  C_MINUTE_LENGTH    = 16;   // yyyy-mm-dd hh:nn
  C_SECOND_LENGTH    = 19;   // yyyy-mm-dd hh:nn:ss
  C_TIME_START       = 12;
  C_FORMAT_TIME      = 'hh:nn';

// Baştaki yyyy-mm-dd.
function TryDay(const AText: string; out ADate: TDateTime): Boolean;
var
  LDay: Integer;
  LMonth: Integer;
  LYear: Integer;
begin
  ADate  := 0;
  Result := (Length(AText) >= C_DATE_LENGTH) and (AText[5] = '-') and (AText[8] = '-') and
    TryStrToInt(Copy(AText, 1, 4), LYear) and TryStrToInt(Copy(AText, 6, 2), LMonth) and
    TryStrToInt(Copy(AText, 9, 2), LDay) and (LYear > 0) and (LMonth > 0) and (LDay > 0) and
    TryEncodeDate(LYear, LMonth, LDay, ADate);
end;

function IsTime(const AText: string): Boolean;
var
  LTime: TDateTime;
begin
  Result := (AText[3] = ':') and TryStrToTime(AText, LTime, TFormatSettings.Invariant);
end;

class function TDateText.Show(const AText: string): string;
var
  LDate: TDateTime;
  LTime: string;
begin
  Result := AText;
  if not TryDay(AText, LDate) then
    Exit;
  if Length(AText) = C_DATE_LENGTH then
    Result := DateToStr(LDate)
  else if ((Length(AText) = C_MINUTE_LENGTH) or (Length(AText) = C_SECOND_LENGTH)) and
    CharInSet(AText[C_DATE_LENGTH + 1], [' ', 'T']) then
  begin
    LTime := Copy(AText, C_TIME_START, MaxInt);
    if IsTime(LTime) then
      Result := DateToStr(LDate) + ' ' + LTime;
  end;
end;

class function TDateText.DayAndTime(ADate: TDateTime): string;
begin
  Result := DateToStr(ADate) + ' ' + FormatDateTime(C_FORMAT_TIME, ADate);
end;

end.
