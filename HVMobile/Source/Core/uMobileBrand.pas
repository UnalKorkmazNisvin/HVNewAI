unit uMobileBrand;

// Marka görselleri ve renkleri (FMX). Görseller uygulamayla dosya olarak dağıtılır (Assets\*.png; Deployment,
// bkz. TMobilePaths.AssetFile). Android'de büyük RCDATA kaynakları FMX stilinin yüklenmesini bozuyordu.
// Renkler tasarım belirteçlerinden (uMobileTheme <- uDesignTokens <- Design\tokens.json) gelir.

interface

uses
  System.UITypes,
  FMX.Graphics,
  FMX.Objects,
  FMX.StdCtrls;

const
  /// Uygulama işareti (H harfli geçişli kare), 192 px PNG.
  C_RES_BRAND_MARK   = 'hv-mobile-mark.png';
  /// Ana sayfa banner'ı (İngilizce slogan), 1200 x 400 PNG.
  C_RES_BRAND_BANNER = 'hv-mobile-banner.png';
  /// Banner'ın en / boy oranı.
  C_BANNER_RATIO     = 3;

type
  TMobileBrand = class
  public
    /// Dağıtılan PNG dosyasını AImage'a yükler. Yüklenemezse loglar, AImage'ı gizler ve False döner.
    class function LoadImage(AImage: TImage; const AFileName: string): Boolean; static;
    /// Marka geçişi: soldan sağa birincil maviden turkuaza (web'deki --hv-color-brand-* geçişi).
    class procedure ApplyGradient(ABrush: TBrush); static;
    class procedure SolidFill(ABrush: TBrush; AColor: TAlphaColor); static;
    /// Yazı tipi boyutu, kalınlığı ve rengi stilden değil koddan gelir.
    class procedure StyleLabel(ALabel: TLabel; ASize: Single; ABold: Boolean; AColor: TAlphaColor); static;
    /// Dolgu rengi birincil marka mavisi olan düğme (TRectangle + içindeki TLabel).
    class procedure StylePrimaryButton(AButton: TRectangle; ACaption: TLabel); static;
    /// Üst çubuktaki yazı düğmesi (TSpeedButton): marka mavisi yazı.
    class procedure StyleBarButton(AButton: TSpeedButton; ASize: Single); static;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  System.IOUtils,
  FMX.Types,
  uDesignTokens,
  uMobileLog,
  uMobilePaths,
  uMobileTheme;

class function TMobileBrand.LoadImage(AImage: TImage; const AFileName: string): Boolean;
var
  LPath: string;
begin
  Result := False;
  LPath  := TMobilePaths.AssetFile(AFileName);
  try
    if TFile.Exists(LPath) then
    begin
      AImage.Bitmap.LoadFromFile(LPath);
      Result := True;
    end
    else
      TMobileLog.Warn('Brand image not found: ' + LPath);
  except
    on E: Exception do
      TMobileLog.Warn(Format('Brand image %s could not be loaded: %s: %s', [LPath, E.ClassName, E.Message]));
  end;
  AImage.Visible := Result;
end;

class procedure TMobileBrand.ApplyGradient(ABrush: TBrush);
begin
  ABrush.Kind                          := TBrushKind.Gradient;
  ABrush.Gradient.Style                := TGradientStyle.Linear;
  ABrush.Gradient.Color                := TMobileTheme.BrandPrimary;
  ABrush.Gradient.Color1               := TMobileTheme.BrandSecondary;
  ABrush.Gradient.StartPosition.Point  := PointF(0, 0.5);
  ABrush.Gradient.StopPosition.Point   := PointF(1, 0.5);
end;

class procedure TMobileBrand.SolidFill(ABrush: TBrush; AColor: TAlphaColor);
begin
  ABrush.Kind  := TBrushKind.Solid;
  ABrush.Color := AColor;
end;

class procedure TMobileBrand.StyleLabel(ALabel: TLabel; ASize: Single; ABold: Boolean; AColor: TAlphaColor);
begin
  ALabel.StyledSettings := ALabel.StyledSettings - [TStyledSetting.Size, TStyledSetting.Style,
    TStyledSetting.FontColor];
  ALabel.TextSettings.Font.Size := ASize;
  if ABold then
    ALabel.TextSettings.Font.Style := [TFontStyle.fsBold]
  else
    ALabel.TextSettings.Font.Style := [];
  ALabel.TextSettings.FontColor := AColor;
end;

class procedure TMobileBrand.StylePrimaryButton(AButton: TRectangle; ACaption: TLabel);
begin
  SolidFill(AButton.Fill, TMobileTheme.BrandPrimary);
  AButton.Stroke.Kind := TBrushKind.None;
  AButton.XRadius     := C_TOKEN_RADIUS_CONTROL;
  AButton.YRadius     := C_TOKEN_RADIUS_CONTROL;
  AButton.Cursor      := crHandPoint;
  ACaption.HitTest    := False;
  ACaption.TextSettings.HorzAlign := TTextAlign.Center;
  StyleLabel(ACaption, C_TOKEN_FONT_SIZE_BODY + 2, True, TMobileTheme.TextOnAccent);
end;

class procedure TMobileBrand.StyleBarButton(AButton: TSpeedButton; ASize: Single);
begin
  AButton.StyledSettings := AButton.StyledSettings - [TStyledSetting.Size, TStyledSetting.Style,
    TStyledSetting.FontColor];
  AButton.TextSettings.Font.Size  := ASize;
  AButton.TextSettings.Font.Style := [TFontStyle.fsBold];
  AButton.TextSettings.FontColor  := TMobileTheme.BrandPrimary;
end;

end.
