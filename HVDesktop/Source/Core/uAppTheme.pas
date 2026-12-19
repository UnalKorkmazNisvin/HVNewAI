unit uAppTheme;

interface

uses
  Vcl.Forms,
  Vcl.Graphics,
  uDesignTokens;

const
  // Tasarım belirteçlerinden (Design\tokens.json -> uDesignTokens; İ6).
  C_COLOR_CRITICAL_BACKGROUND = C_TOKEN_COLOR_STATUS_CRITICAL_BACKGROUND;
  C_COLOR_SUCCESS_BACKGROUND  = C_TOKEN_COLOR_STATUS_SUCCESS_BACKGROUND;
  C_COLOR_TEXT_PRIMARY        = C_TOKEN_COLOR_TEXT_PRIMARY;
  C_COLOR_TEXT_SECONDARY      = C_TOKEN_COLOR_TEXT_SECONDARY;

type
  /// WinUI 3 görünümü: Windows 11 VCL stili ve Segoe UI Variable yazı tipi.
  /// Stil projeye eklenmemişse uygulama Windows'un varsayılan görünümüyle açılır.
  TAppTheme = class
  public
    class procedure Apply; static;
    class procedure ApplyTo(AForm: TForm); static;
    class function BodyFontName: string; static;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Themes;

const
  C_STYLE_NAME    = 'Windows11 Modern Light';
  C_FONT_FALLBACK = 'Segoe UI';

class procedure TAppTheme.Apply;
begin
  TStyleManager.TrySetStyle(C_STYLE_NAME, False);
end;

// Belirteçteki listeden (font.family.desktop) makinede bulunan ilk yazı tipi. Segoe UI Variable Windows 11 ile
// gelir; Windows 10'da Segoe UI kullanılır.
class function TAppTheme.BodyFontName: string;
var
  LName: string;
begin
  for LName in C_TOKEN_FONT_FAMILY_DESKTOP.Split([',']) do
    if Screen.Fonts.IndexOf(Trim(LName)) >= 0 then
      Exit(Trim(LName));
  Result := C_FONT_FALLBACK;
end;

class procedure TAppTheme.ApplyTo(AForm: TForm);
begin
  AForm.Font.Name := BodyFontName;
end;

end.
