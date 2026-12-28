unit uStatePanel;

interface

uses
  Winapi.Messages,
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  uViewState;

type
  /// Ortak durum paneli (İ11): bir listenin (ızgaranın) üstüne yerleşir ve yükleniyor / kayıt yok / aramaya uyan
  /// yok / yetki yok / bağlantı yok / hata durumunu simge, başlık ve açıklamayla gösterir. Bağlantı ve sunucu
  /// hatalarında "Try again" düğmesi çıkar ve AOnRetry çağrılır. vsData durumunda gizlenir.
  /// Izgaranın sabit (başlık) satırları açık kalır; panel onların altından başlar.
  /// Izgarayı kendisi izler: ızgara yer ya da boy değiştirince (ör. dar pencerede üstündeki süzgeç ikinci satıra
  /// geçince) panel de aynı anda taşınır. Bu yüzden panele Anchors verilmez; o, eski yerine geri çekerdi.
  TStatePanel = class(TPanel)
  strict private
    FDetail: TLabel;
    FGlyph: TLabel;
    FHost: TControl;
    FHostProc: TWndMethod;
    FOnRetry: TNotifyEvent;
    FRetry: TButton;
    FState: TViewState;
    FTitle: TLabel;
    procedure Arrange;
    procedure HostWndProc(var AMessage: TMessage);
    procedure RetryClick(Sender: TObject);
    function ScalePx(AValue: Integer): Integer;
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
    procedure Resize; override;
  public
    /// AHost: üstüne yerleşilecek kontrol (genellikle liste ızgarası). Panel AHost'un sahibi tarafından yok edilir.
    constructor CreateOver(AHost: TControl; AOnRetry: TNotifyEvent);
    destructor Destroy; override;
    procedure ShowState(AState: TViewState; const ADetail: string = '');
    /// Paneli ızgaranın o anki yerine oturtur; ızgaranın başlık yüksekliği değişince çağrılır.
    procedure FitToHost;
    /// Kayıt sayılarına göre vsEmpty / vsNoMatch gösterir ya da (kayıt varsa) paneli gizler.
    procedure ShowRows(ATotal: Integer; AVisible: Integer);
    /// Arka plandaki istekte yakalanan hatayı gösterir; durum hatanın türünden bulunur.
    procedure ShowError(AState: TViewState; const AMessage: string);
    class function Title(AState: TViewState): string; static;
    class function Glyph(AState: TViewState): string; static;
    property State: TViewState read FState;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Vcl.Graphics,
  Vcl.Grids,
  uDesignTokens,
  uNavPane,
  uLocalizer;

const
  C_BASE_PPI       = 96;
  C_GLYPH_SIZE     = 32;
  C_TITLE_SIZE     = 15;
  C_DETAIL_SIZE    = 12;
  C_GAP            = 8;
  C_SIDE_MARGIN    = 24;
  C_MAX_TEXT_WIDTH = 480;
  C_BUTTON_WIDTH   = 110;
  C_BUTTON_HEIGHT  = 32;

  C_GLYPH_LOADING   = #$E895;  // Sync
  C_GLYPH_EMPTY     = #$E7C3;  // Page
  C_GLYPH_NO_MATCH  = #$E721;  // Search
  C_GLYPH_NO_ACCESS = #$E72E;  // Lock
  C_GLYPH_OFFLINE   = #$E774;  // Globe
  C_GLYPH_ERROR     = #$E7BA;  // Warning

{ TStatePanel }

constructor TStatePanel.CreateOver(AHost: TControl; AOnRetry: TNotifyEvent);
begin
  inherited Create(AHost.Owner);
  FHost    := AHost;
  FOnRetry := AOnRetry;
  FState   := vsData;
  Visible  := False;
  Parent   := AHost.Parent;
  BevelOuter := bvNone;
  ShowCaption := False;
  TNavPane.ColorPanel(Self, C_TOKEN_COLOR_SURFACE_CARD);
  Anchors := [akLeft, akTop];

  FGlyph := TLabel.Create(Self);
  FGlyph.Parent     := Self;
  FGlyph.AutoSize   := False;
  FGlyph.Alignment  := taCenter;
  FGlyph.Font.Name  := TNavPane.IconFontName;
  FGlyph.Font.Color := C_TOKEN_COLOR_TEXT_SECONDARY;

  FTitle := TLabel.Create(Self);
  FTitle.Parent     := Self;
  FTitle.AutoSize   := False;
  FTitle.Alignment  := taCenter;
  FTitle.WordWrap   := True;
  FTitle.Font.Style := [fsBold];
  FTitle.Font.Color := C_TOKEN_COLOR_TEXT_PRIMARY;

  FDetail := TLabel.Create(Self);
  FDetail.Parent     := Self;
  FDetail.AutoSize   := False;
  FDetail.Alignment  := taCenter;
  FDetail.WordWrap   := True;
  FDetail.Font.Color := C_TOKEN_COLOR_TEXT_SECONDARY;

  FRetry := TButton.Create(Self);
  FRetry.Parent  := Self;
  FRetry.Caption := TLocalizer.Text('State.Retry', 'Try again');
  FRetry.OnClick := RetryClick;

  FHost.FreeNotification(Self);
  FHostProc        := FHost.WindowProc;
  FHost.WindowProc := HostWndProc;
end;

destructor TStatePanel.Destroy;
begin
  if FHost <> nil then
    FHost.WindowProc := FHostProc;
  FHost := nil;
  inherited;
end;

procedure TStatePanel.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;
  if (AOperation = opRemove) and (AComponent = FHost) then
  begin
    FHost.WindowProc := FHostProc;
    FHost            := nil;
  end;
end;

// Izgaranın yeri formun OnResize'ından sonra da değişebilir; doğru an ızgaranın kendi iletisidir.
procedure TStatePanel.HostWndProc(var AMessage: TMessage);
begin
  FHostProc(AMessage);
  if (AMessage.Msg = WM_WINDOWPOSCHANGED) and (FHost <> nil) and Visible and
    ((ComponentState + FHost.ComponentState) * [csDestroying, csLoading] = []) then
    FitToHost;
end;

function TStatePanel.ScalePx(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, C_BASE_PPI);
end;

class function TStatePanel.Title(AState: TViewState): string;
begin
  case AState of
    vsLoading:
      Result := TLocalizer.Text('State.Loading', 'Loading...');
    vsEmpty:
      Result := TLocalizer.Text('State.Empty', 'There are no records yet');
    vsNoMatch:
      Result := TLocalizer.Text('State.NoMatch', 'No records match your search');
    vsNoAccess:
      Result := TLocalizer.Text('State.NoAccess', 'You do not have permission to view this');
    vsOffline:
      Result := TLocalizer.Text('State.Offline', 'Cannot reach the server');
    vsError:
      Result := TLocalizer.Text('State.Error', 'The data could not be loaded');
  else
    Result := '';
  end;
end;

class function TStatePanel.Glyph(AState: TViewState): string;
begin
  case AState of
    vsLoading:
      Result := C_GLYPH_LOADING;
    vsEmpty:
      Result := C_GLYPH_EMPTY;
    vsNoMatch:
      Result := C_GLYPH_NO_MATCH;
    vsNoAccess:
      Result := C_GLYPH_NO_ACCESS;
    vsOffline:
      Result := C_GLYPH_OFFLINE;
    vsError:
      Result := C_GLYPH_ERROR;
  else
    Result := '';
  end;
end;

// Izgaranın sabit satırları görünür kalsın diye panel onların altından başlar.
procedure TStatePanel.FitToHost;
var
  LRect: TRect;
  LRow: Integer;
begin
  if FHost = nil then
    Exit;
  LRect := FHost.BoundsRect;
  if FHost is TDrawGrid then
  begin
    for LRow := 0 to TDrawGrid(FHost).FixedRows - 1 do
      Inc(LRect.Top, TDrawGrid(FHost).RowHeights[LRow] + TDrawGrid(FHost).GridLineWidth);
    Inc(LRect.Left);
    Dec(LRect.Right);
    Dec(LRect.Bottom);
  end;
  BoundsRect := LRect;
end;

procedure TStatePanel.Arrange;
var
  LDetailHeight: Integer;
  LTextWidth: Integer;
  LTitleHeight: Integer;
  LTop: Integer;
  LTotal: Integer;
begin
  if FGlyph = nil then
    Exit;
  FGlyph.Font.Height  := -ScalePx(C_GLYPH_SIZE);
  FTitle.Font.Height  := -ScalePx(C_TITLE_SIZE);
  FDetail.Font.Height := -ScalePx(C_DETAIL_SIZE);
  LTextWidth := Max(ScalePx(C_BUTTON_WIDTH), Min(ScalePx(C_MAX_TEXT_WIDTH), ClientWidth - 2 * ScalePx(C_SIDE_MARGIN)));
  FGlyph.SetBounds(0, 0, ClientWidth, ScalePx(C_GLYPH_SIZE + C_GAP));
  FTitle.Width := LTextWidth;
  FTitle.AutoSize := True;
  FTitle.AutoSize := False;
  FTitle.Width := LTextWidth;
  LTitleHeight := FTitle.Height;
  LDetailHeight := 0;
  FDetail.Visible := FDetail.Caption <> '';
  if FDetail.Visible then
  begin
    FDetail.Width := LTextWidth;
    FDetail.AutoSize := True;
    FDetail.AutoSize := False;
    FDetail.Width := LTextWidth;
    LDetailHeight := FDetail.Height + ScalePx(C_GAP);
  end;
  LTotal := FGlyph.Height + LTitleHeight + LDetailHeight;
  if FRetry.Visible then
    Inc(LTotal, ScalePx(C_GAP * 2 + C_BUTTON_HEIGHT));
  LTop := Max(ScalePx(C_GAP), (ClientHeight - LTotal) div 2);
  FGlyph.Top := LTop;
  Inc(LTop, FGlyph.Height);
  FTitle.SetBounds((ClientWidth - LTextWidth) div 2, LTop, LTextWidth, LTitleHeight);
  Inc(LTop, LTitleHeight + ScalePx(C_GAP));
  if FDetail.Visible then
  begin
    FDetail.SetBounds((ClientWidth - LTextWidth) div 2, LTop, LTextWidth, FDetail.Height);
    Inc(LTop, LDetailHeight);
  end;
  FRetry.SetBounds((ClientWidth - ScalePx(C_BUTTON_WIDTH)) div 2, LTop + ScalePx(C_GAP),
    ScalePx(C_BUTTON_WIDTH), ScalePx(C_BUTTON_HEIGHT));
end;

procedure TStatePanel.Resize;
begin
  inherited;
  Arrange;
end;

procedure TStatePanel.ShowState(AState: TViewState; const ADetail: string);
begin
  FState := AState;
  if AState = vsData then
  begin
    Visible := False;
    Exit;
  end;
  FGlyph.Caption  := Glyph(AState);
  FTitle.Caption  := Title(AState);
  FDetail.Caption := ADetail;
  FRetry.Visible  := TViewStates.CanRetry(AState) and Assigned(FOnRetry);
  FitToHost;
  Visible := True;
  BringToFront;
  Arrange;
end;

procedure TStatePanel.ShowRows(ATotal: Integer; AVisible: Integer);
begin
  ShowState(TViewStates.OfRows(ATotal, AVisible));
end;

procedure TStatePanel.ShowError(AState: TViewState; const AMessage: string);
begin
  // Hata sınıflandırılamadıysa (vsData geldiyse) genel hata gösterilir.
  if AState in [vsData, vsLoading, vsEmpty, vsNoMatch] then
    ShowState(vsError, AMessage)
  else
    ShowState(AState, AMessage);
end;

procedure TStatePanel.RetryClick(Sender: TObject);
begin
  if Assigned(FOnRetry) then
    FOnRetry(Self);
end;

end.
