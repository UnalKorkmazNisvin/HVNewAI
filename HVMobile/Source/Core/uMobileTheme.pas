unit uMobileTheme;

// Tasarım belirteçlerinin (HVDesktop\Source\Core\uDesignTokens.pas, Design\tokens.json'dan üretilir) FMX
// karşılığı. Belirteçler VCL TColor ($00BBGGRR); FMX TAlphaColor ($AARRGGBB) ister.

interface

uses
  System.UITypes;

type
  TMobileTheme = class
  public
    /// TColor ($00BBGGRR) -> opak TAlphaColor ($FFRRGGBB).
    class function ToAlpha(AColor: TColor): TAlphaColor; static;
    class function Accent: TAlphaColor; static;
    class function TextSecondary: TAlphaColor; static;
    class function Critical: TAlphaColor; static;
    class function SurfaceContent: TAlphaColor; static;
  end;

implementation

uses
  uDesignTokens;

class function TMobileTheme.ToAlpha(AColor: TColor): TAlphaColor;
var
  LRgb: Cardinal;
begin
  LRgb   := Cardinal(AColor) and $00FFFFFF;
  Result := $FF000000 or ((LRgb and $FF) shl 16) or (LRgb and $FF00) or ((LRgb shr 16) and $FF);
end;

class function TMobileTheme.Accent: TAlphaColor;
begin
  Result := ToAlpha(C_TOKEN_COLOR_ACCENT_DEFAULT);
end;

class function TMobileTheme.TextSecondary: TAlphaColor;
begin
  Result := ToAlpha(C_TOKEN_COLOR_TEXT_SECONDARY);
end;

class function TMobileTheme.Critical: TAlphaColor;
begin
  Result := ToAlpha(C_TOKEN_COLOR_STATUS_CRITICAL);
end;

class function TMobileTheme.SurfaceContent: TAlphaColor;
begin
  Result := ToAlpha(C_TOKEN_COLOR_SURFACE_CONTENT);
end;

end.
