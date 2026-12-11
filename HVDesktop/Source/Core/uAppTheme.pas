unit uAppTheme;

interface

uses
  Vcl.Forms,
  Vcl.Graphics;

const
  // WinUI 3 açık tema renkleri (TColor = $00BBGGRR)
  C_COLOR_CRITICAL_BACKGROUND = TColor($00E9E7FD);  // #FDE7E9
  C_COLOR_SUCCESS_BACKGROUND  = TColor($00DDF6DF);  // #DFF6DD
  C_COLOR_TEXT_PRIMARY        = TColor($001A1A1A);  // #1A1A1A
  C_COLOR_TEXT_SECONDARY      = TColor($005C5C5C);  // #5C5C5C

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
  Vcl.Themes;

const
  C_STYLE_NAME    = 'Windows11 Modern Light';
  C_FONT_VARIABLE = 'Segoe UI Variable Text';
  C_FONT_FALLBACK = 'Segoe UI';

class procedure TAppTheme.Apply;
begin
  TStyleManager.TrySetStyle(C_STYLE_NAME, False);
end;

class function TAppTheme.BodyFontName: string;
begin
  // Segoe UI Variable Windows 11 ile gelir; Windows 10'da Segoe UI kullanılır.
  if Screen.Fonts.IndexOf(C_FONT_VARIABLE) >= 0 then
    Result := C_FONT_VARIABLE
  else
    Result := C_FONT_FALLBACK;
end;

class procedure TAppTheme.ApplyTo(AForm: TForm);
begin
  AForm.Font.Name := BodyFontName;
end;

end.
