unit uMobileTiles;

// Mobil menü ızgarası: grup başlıkları ve altında iki sütunlu dokunmatik kutucuklar (ana menüdeki modüller,
// modül menüsündeki formlar). Kutucuklar kodla oluşturulur; genişlik değişince Relayout ile yeniden dizilir.
// Simge yerine adın baş harfleri marka geçişli bir dairede gösterilir (platformdan bağımsız, ikon yazı tipi gerekmez).

interface

uses
  System.SysUtils,
  System.Types,
  System.UITypes,
  System.Classes,
  System.Character,
  FMX.Types,
  FMX.Graphics,
  FMX.Controls,
  FMX.Layouts,
  FMX.Objects,
  FMX.StdCtrls;

type
  TMobileTile = record
    Title: string;
    /// Boş değilse kutucuk bu başlığın altında durur; aynı grubun kutucukları art arda gelir.
    Group: string;
    /// Küçük alt satır (ör. "No permission").
    Detail: string;
    Enabled: Boolean;
    /// Tıklamada Sender (TControl) üzerinden okunur.
    Tag: Integer;
  end;

  TMobileTileGrid = class
  strict private
    FContainer: TLayout;
    FLastWidth: Single;
    FLayingOut: Boolean;
    FHeaders: TArray<TLabel>;
    FHeaderIndex: TArray<Integer>;
    FOnClick: TNotifyEvent;
    FTiles: TArray<TMobileTile>;
    FViews: TArray<TRectangle>;
    function CreateTile(const ATile: TMobileTile): TRectangle;
    function CreateHeader(const AText: string): TLabel;
    procedure LayoutTiles;
  public
    constructor Create(AContainer: TLayout; AOnClick: TNotifyEvent);
    procedure Clear;
    procedure SetTiles(const ATiles: TArray<TMobileTile>);
    /// Kutucukları kabın genişliğine göre dizer ve kabın yüksekliğini içeriğe göre ayarlar.
    procedure Relayout;
    /// Kabın OnResize'ından çağrılır: yalnızca genişlik değiştiyse ve dizilim sürmüyorsa yeniden dizer.
    /// Relayout kabın yüksekliğini değiştirir; bu da yeniden OnResize doğurur, sonsuz döngüye girilmez.
    procedure ContainerResized;
    /// "Transfer ve Hizmetler" -> "TH", "Otel" -> "OT".
    class function Initials(const ATitle: string): string; static;
  end;

implementation

uses
  uDesignTokens,
  uMobileTheme,
  uMobileBrand;

const
  C_COLUMNS        = 2;
  C_GAP            = 12;
  C_TILE_HEIGHT    = 124;
  C_TILE_RADIUS    = 12;
  C_BADGE_SIZE     = 40;
  C_HEADER_HEIGHT  = 36;
  C_HEADER_TOP     = 8;
  C_TITLE_SIZE     = 15;
  C_DISABLED_ALPHA = 0.5;

constructor TMobileTileGrid.Create(AContainer: TLayout; AOnClick: TNotifyEvent);
begin
  inherited Create;
  FContainer := AContainer;
  FOnClick   := AOnClick;
end;

procedure TMobileTileGrid.Clear;
var
  LIndex: Integer;
begin
  for LIndex := FContainer.ChildrenCount - 1 downto 0 do
    FContainer.Children[LIndex].Free;
  FTiles       := nil;
  FViews       := nil;
  FHeaders     := nil;
  FHeaderIndex := nil;
  FContainer.Height := 0;
end;

class function TMobileTileGrid.Initials(const ATitle: string): string;
var
  LWord: string;
  LWords: TArray<string>;
begin
  Result := '';
  LWords := ATitle.Trim.Split([' ', '-', '/'], TStringSplitOptions.ExcludeEmpty);
  // Büyük harfle başlayan kelimelerin baş harfleri ("ve", "and" gibi bağlaçlar atlanır).
  for LWord in LWords do
  begin
    if (Length(Result) < 2) and (LWord.Chars[0] = LWord.Chars[0].ToUpper) and LWord.Chars[0].IsLetterOrDigit then
      Result := Result + LWord.Chars[0];
  end;
  if (Length(Result) < 2) and (Length(LWords) > 0) then
    Result := LWords[0].Substring(0, 2);
  Result := Result.ToUpper;
end;

function TMobileTileGrid.CreateHeader(const AText: string): TLabel;
begin
  Result := TLabel.Create(FContainer);
  Result.Parent := FContainer;
  Result.Height := C_HEADER_HEIGHT;
  Result.Text   := AText.ToUpper;
  Result.TextSettings.WordWrap := False;
  Result.TextSettings.Trimming := TTextTrimming.Character;
  Result.TextSettings.VertAlign := TTextAlign.Trailing;
  TMobileBrand.StyleLabel(Result, C_TOKEN_FONT_SIZE_CAPTION + 1, True, TMobileTheme.BrandPrimary);
end;

function TMobileTileGrid.CreateTile(const ATile: TMobileTile): TRectangle;
var
  LBadge: TCircle;
  LDetail: TLabel;
  LInitials: TLabel;
  LTitle: TLabel;
begin
  Result := TRectangle.Create(FContainer);
  Result.Parent  := FContainer;
  Result.Height  := C_TILE_HEIGHT;
  Result.XRadius := C_TILE_RADIUS;
  Result.YRadius := C_TILE_RADIUS;
  Result.Padding.Rect := RectF(C_GAP, C_GAP, C_GAP, C_GAP);
  TMobileBrand.SolidFill(Result.Fill, TMobileTheme.SurfaceCard);
  Result.Stroke.Color := TMobileTheme.Border;
  Result.Tag     := ATile.Tag;
  Result.Cursor  := crHandPoint;
  Result.OnClick := FOnClick;
  if not ATile.Enabled then
    Result.Opacity := C_DISABLED_ALPHA;

  LBadge := TCircle.Create(Result);
  LBadge.Parent  := Result;
  LBadge.Align   := TAlignLayout.None;
  LBadge.SetBounds(C_GAP, C_GAP, C_BADGE_SIZE, C_BADGE_SIZE);
  LBadge.HitTest := False;
  LBadge.Stroke.Kind := TBrushKind.None;
  TMobileBrand.ApplyGradient(LBadge.Fill);

  LInitials := TLabel.Create(LBadge);
  LInitials.Parent  := LBadge;
  LInitials.Align   := TAlignLayout.Client;
  LInitials.HitTest := False;
  LInitials.Text    := Initials(ATile.Title);
  LInitials.TextSettings.HorzAlign := TTextAlign.Center;
  LInitials.TextSettings.WordWrap  := False;
  TMobileBrand.StyleLabel(LInitials, C_TOKEN_FONT_SIZE_BODY, True, TMobileTheme.TextOnAccent);

  LDetail := TLabel.Create(Result);
  LDetail.Parent  := Result;
  LDetail.Align   := TAlignLayout.Bottom;
  LDetail.Height  := 18;
  LDetail.HitTest := False;
  LDetail.Text    := ATile.Detail;
  LDetail.Visible := ATile.Detail <> '';
  LDetail.TextSettings.WordWrap := False;
  LDetail.TextSettings.Trimming := TTextTrimming.Character;
  TMobileBrand.StyleLabel(LDetail, C_TOKEN_FONT_SIZE_CAPTION, False, TMobileTheme.TextSecondary);

  LTitle := TLabel.Create(Result);
  LTitle.Parent  := Result;
  LTitle.Align   := TAlignLayout.Bottom;
  LTitle.Height  := 40;
  LTitle.HitTest := False;
  LTitle.Text    := ATile.Title;
  LTitle.TextSettings.WordWrap  := True;
  LTitle.TextSettings.Trimming  := TTextTrimming.Character;
  LTitle.TextSettings.VertAlign := TTextAlign.Trailing;
  TMobileBrand.StyleLabel(LTitle, C_TITLE_SIZE, True, TMobileTheme.TextPrimary);
end;

procedure TMobileTileGrid.SetTiles(const ATiles: TArray<TMobileTile>);
var
  LGroup: string;
  LIndex: Integer;
begin
  Clear;
  FTiles := ATiles;
  SetLength(FViews, Length(ATiles));
  SetLength(FHeaderIndex, Length(ATiles));
  LGroup := '';
  for LIndex := 0 to High(ATiles) do
  begin
    // Yeni grup başlar: başlık etiketi; grupsuz kutucuk önceki grubu kapatır.
    FHeaderIndex[LIndex] := -1;
    if (ATiles[LIndex].Group <> '') and (ATiles[LIndex].Group <> LGroup) then
    begin
      FHeaders := FHeaders + [CreateHeader(ATiles[LIndex].Group)];
      FHeaderIndex[LIndex] := High(FHeaders);
    end;
    LGroup := ATiles[LIndex].Group;
    FViews[LIndex] := CreateTile(ATiles[LIndex]);
  end;
  Relayout;
end;

procedure TMobileTileGrid.ContainerResized;
begin
  if FLayingOut or (Abs(FContainer.Width - FLastWidth) < 0.5) then
    Exit;
  Relayout;
end;

procedure TMobileTileGrid.Relayout;
begin
  if FLayingOut then
    Exit;
  FLayingOut := True;
  try
    LayoutTiles;
  finally
    FLayingOut := False;
  end;
end;

procedure TMobileTileGrid.LayoutTiles;
var
  LColumn: Integer;
  LIndex: Integer;
  LTileWidth: Single;
  LY: Single;
begin
  FLastWidth := FContainer.Width;
  LTileWidth := (FContainer.Width - (C_COLUMNS - 1) * C_GAP) / C_COLUMNS;
  if LTileWidth < 1 then
    LTileWidth := 1;
  LY      := 0;
  LColumn := 0;
  for LIndex := 0 to High(FViews) do
  begin
    if FHeaderIndex[LIndex] >= 0 then
    begin
      // Başlık her zaman yeni satırda.
      if LColumn > 0 then
        LY := LY + C_TILE_HEIGHT + C_GAP;
      LColumn := 0;
      FHeaders[FHeaderIndex[LIndex]].SetBounds(0, LY + C_HEADER_TOP, FContainer.Width, C_HEADER_HEIGHT);
      LY := LY + C_HEADER_TOP + C_HEADER_HEIGHT + C_GAP / 2;
    end
    else if (LIndex > 0) and (FTiles[LIndex].Group = '') and (FTiles[LIndex - 1].Group <> '') and (LColumn > 0) then
    begin
      // Grup bitti: grupsuz kutucuk yeni satırdan başlar.
      LY      := LY + C_TILE_HEIGHT + C_GAP;
      LColumn := 0;
    end;
    FViews[LIndex].SetBounds(LColumn * (LTileWidth + C_GAP), LY, LTileWidth, C_TILE_HEIGHT);
    Inc(LColumn);
    if LColumn = C_COLUMNS then
    begin
      LColumn := 0;
      LY      := LY + C_TILE_HEIGHT + C_GAP;
    end;
  end;
  if LColumn > 0 then
    LY := LY + C_TILE_HEIGHT + C_GAP;
  FContainer.Height := LY;
end;

end.
