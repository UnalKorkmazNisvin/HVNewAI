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
    class function SurfaceCard: TAlphaColor; static;
    class function TextPrimary: TAlphaColor; static;
    class function TextOnAccent: TAlphaColor; static;
    class function Border: TAlphaColor; static;
    /// Marka renkleri (Design\tokens.json color.brand): mavi, turkuaz, sarı vurgu ve açık zemin.
    class function BrandPrimary: TAlphaColor; static;
    class function BrandSecondary: TAlphaColor; static;
    class function BrandHighlight: TAlphaColor; static;
    class function BrandSurface: TAlphaColor; static;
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

class function TMobileTheme.SurfaceCard: TAlphaColor;
begin
  Result := ToAlpha(C_TOKEN_COLOR_SURFACE_CARD);
end;

class function TMobileTheme.TextPrimary: TAlphaColor;
begin
  Result := ToAlpha(C_TOKEN_COLOR_TEXT_PRIMARY);
end;

class function TMobileTheme.TextOnAccent: TAlphaColor;
begin
  Result := ToAlpha(C_TOKEN_COLOR_TEXT_ON_ACCENT);
end;

class function TMobileTheme.Border: TAlphaColor;
begin
  Result := ToAlpha(C_TOKEN_COLOR_BORDER_DEFAULT);
end;

class function TMobileTheme.BrandPrimary: TAlphaColor;
begin
  Result := ToAlpha(C_TOKEN_COLOR_BRAND_PRIMARY);
end;

class function TMobileTheme.BrandSecondary: TAlphaColor;
begin
  Result := ToAlpha(C_TOKEN_COLOR_BRAND_SECONDARY);
end;

class function TMobileTheme.BrandHighlight: TAlphaColor;
begin
  Result := ToAlpha(C_TOKEN_COLOR_BRAND_HIGHLIGHT);
end;

class function TMobileTheme.BrandSurface: TAlphaColor;
begin
  Result := ToAlpha(C_TOKEN_COLOR_BRAND_SURFACE);
end;

end.
