unit uAppBanner;

interface

uses
  Vcl.ExtCtrls;

type
  /// Uygulamanın banner görseli (exe içinde 2x çözünürlükte PNG, RCDATA HV_LOGIN_BANNER).
  /// Giriş formunda ve sistem mesaj diyaloğunda kullanılır.
  TAppBanner = class
  public
    /// Banner'ı AImage'ın o anki piksel boyutuna kaliteli (HALFTONE) ölçekleyerek çizer; böylece
    /// %100 - %200 ekran ölçeklerinde yazılar net kalır. Banner yüklenemezse hata loglanır,
    /// AImage gizlenir ve False döner (çağıran form açılmaya devam eder).
    class function Render(AImage: TImage): Boolean; static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Graphics,
  Vcl.Imaging.pngimage,
  uClientLog;

const
  C_BANNER_RESOURCE = 'HV_LOGIN_BANNER';

function LoadBannerBitmap: TBitmap;
var
  LPng: TPngImage;
  LStream: TResourceStream;
begin
  LStream := TResourceStream.Create(HInstance, C_BANNER_RESOURCE, RT_RCDATA);
  try
    LPng := TPngImage.Create;
    try
      LPng.LoadFromStream(LStream);
      Result := TBitmap.Create;
      try
        Result.Assign(LPng);
      except
        Result.Free;
        raise;
      end;
    finally
      LPng.Free;
    end;
  finally
    LStream.Free;
  end;
end;

class function TAppBanner.Render(AImage: TImage): Boolean;
var
  LSource: TBitmap;
  LTarget: TBitmap;
begin
  Result := True;
  try
    LSource := LoadBannerBitmap;
    try
      LTarget := TBitmap.Create;
      try
        LTarget.PixelFormat := pf24bit;
        LTarget.SetSize(AImage.Width, AImage.Height);
        SetStretchBltMode(LTarget.Canvas.Handle, HALFTONE);
        SetBrushOrgEx(LTarget.Canvas.Handle, 0, 0, nil);
        StretchBlt(LTarget.Canvas.Handle, 0, 0, LTarget.Width, LTarget.Height,
          LSource.Canvas.Handle, 0, 0, LSource.Width, LSource.Height, SRCCOPY);
        AImage.Picture.Assign(LTarget);
      finally
        LTarget.Free;
      end;
    finally
      LSource.Free;
    end;
  except
    on E: Exception do
    begin
      TClientLog.Error('Banner could not be loaded: ' + E.Message);
      AImage.Visible := False;
      Result         := False;
    end;
  end;
end;

end.
