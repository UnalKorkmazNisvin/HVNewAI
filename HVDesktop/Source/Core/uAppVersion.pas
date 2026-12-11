unit uAppVersion;

interface

uses
  Vcl.StdCtrls;

type
  /// Exe'nin derleme bilgisi: sürüm ve telif metni VersionInfo kaynağından (Project Options >
  /// Version Info), derleme zamanı PE başlığındaki TimeDateStamp'ten okunur. Sabit metin yoktur.
  TAppVersionInfo = record
    Version: string;
    BuildDate: TDateTime;
    Copyright: string;
  end;

  TAppVersion = class
  strict private
    class function ReadBuildDate: TDateTime; static;
    class procedure ReadVersionResource(var AInfo: TAppVersionInfo); static;
  public
    class function Info: TAppVersionInfo; static;
    /// "v1.0.1.25 · 2026-12-11 14:32" ve (varsa) altında telif satırı.
    class function FooterText: string; static;
    /// Formların altındaki bilgi etiketini doldurur ve biçimler (Login, arama formu).
    class procedure ApplyTo(ALabel: TLabel); static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.DateUtils,
  uAppTheme;

const
  C_VERSION_COPYRIGHT_KEY = '\StringFileInfo\%.4x%.4x\LegalCopyright';
  C_VERSION_TRANSLATION   = '\VarFileInfo\Translation';
  C_BUILD_DATE_FORMAT     = 'yyyy-mm-dd hh:nn';
  // Bu yıldan eski TimeDateStamp geçersiz sayılır (eski bağlayıcıların sabit 1992 değeri gibi).
  C_MIN_VALID_BUILD_YEAR  = 2020;

class function TAppVersion.Info: TAppVersionInfo;
begin
  Result.Version   := '';
  Result.Copyright := '';
  Result.BuildDate := ReadBuildDate;
  ReadVersionResource(Result);
end;

// Bağlayıcının yazdığı zaman (UTC) yerel saate çevrilir. Geçersizse exe dosyasının tarihi kullanılır.
class function TAppVersion.ReadBuildDate: TDateTime;
var
  LDosHeader: PImageDosHeader;
  LNtHeaders: PImageNtHeaders;
  LStamp: Cardinal;
begin
  LDosHeader := PImageDosHeader(HInstance);
  LNtHeaders := PImageNtHeaders(NativeUInt(HInstance) + NativeUInt(LDosHeader._lfanew));
  LStamp     := LNtHeaders.FileHeader.TimeDateStamp;
  Result     := TTimeZone.Local.ToLocalTime(UnixToDateTime(LStamp, True));
  if YearOf(Result) < C_MIN_VALID_BUILD_YEAR then
  begin
    if not FileAge(GetModuleName(HInstance), Result) then
      Result := 0;
  end;
end;

class procedure TAppVersion.ReadVersionResource(var AInfo: TAppVersionInfo);
var
  LBuffer: TBytes;
  LFileName: string;
  LFixed: PVSFixedFileInfo;
  LHandle: DWORD;
  LLength: UINT;
  LSize: DWORD;
  LTranslation: PLongWord;
  LValue: Pointer;
begin
  LFileName := GetModuleName(HInstance);
  LSize     := GetFileVersionInfoSize(PChar(LFileName), LHandle);
  if LSize = 0 then
    Exit;
  SetLength(LBuffer, LSize);
  if GetFileVersionInfo(PChar(LFileName), 0, LSize, @LBuffer[0]) then
  begin
    if VerQueryValue(@LBuffer[0], '\', LValue, LLength) and (LLength >= SizeOf(TVSFixedFileInfo)) then
    begin
      LFixed        := PVSFixedFileInfo(LValue);
      AInfo.Version := Format('%d.%d.%d.%d', [HiWord(LFixed.dwFileVersionMS), LoWord(LFixed.dwFileVersionMS),
        HiWord(LFixed.dwFileVersionLS), LoWord(LFixed.dwFileVersionLS)]);
    end;
    // Telif metni kaynağın ilk dil / kod sayfası bloğundan okunur.
    if VerQueryValue(@LBuffer[0], C_VERSION_TRANSLATION, LValue, LLength) and (LLength >= SizeOf(LongWord)) then
    begin
      LTranslation := PLongWord(LValue);
      if VerQueryValue(@LBuffer[0], PChar(Format(C_VERSION_COPYRIGHT_KEY,
        [LoWord(LTranslation^), HiWord(LTranslation^)])), LValue, LLength) and (LLength > 0) then
        AInfo.Copyright := Trim(string(PChar(LValue)));
    end;
  end;
end;

class function TAppVersion.FooterText: string;
var
  LInfo: TAppVersionInfo;
begin
  LInfo  := Info;
  Result := '';
  if LInfo.Version <> '' then
    Result := 'v' + LInfo.Version;
  if LInfo.BuildDate > 0 then
    Result := Result + ' · ' + FormatDateTime(C_BUILD_DATE_FORMAT, LInfo.BuildDate);
  if LInfo.Copyright <> '' then
    Result := Result + sLineBreak + LInfo.Copyright;
end;

class procedure TAppVersion.ApplyTo(ALabel: TLabel);
begin
  ALabel.Font.Name  := TAppTheme.BodyFontName;
  ALabel.Font.Color := C_COLOR_TEXT_SECONDARY;
  ALabel.Caption    := FooterText;
end;

end.
