unit fChat;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  uRealtimeClient;

type
  /// Soldaki listede bir konuşma ([workspace].[GetChannelsList]).
  TChatChannel = record
    ChannelID: Integer;
    Category: Integer;
    PeerUserID: Integer;
    IconID: Integer;
    UnreadCount: Integer;
    /// 0 üye değil (duyuru okuyucusu), 1 üye, 2 yönetici.
    MyRole: Integer;
    IsClosed: Boolean;
    LastMessageAt: TDateTime;
    Name: string;
    Topic: string;
    LastText: string;
  end;

  /// Sağdaki listede bir mesaj ([workspace].[GetMessagesList]).
  TChatMessage = record
    MessageID: Int64;
    SenderID: Integer;
    IsMine: Boolean;
    CreatedAt: TDateTime;
    SenderName: string;
    Body: string;
  end;

  TChatLoad = (clInitial, clNewer, clOlder);

  /// Mesajlaşma ekranı (Workspace > Messaging): Chat (View 1), Channels (2), Announcements (3). Üç form aynı
  /// ekranı açar; ekran yalnızca kendi türündeki konuşmaları listeler. Modülün sağ tarafına gömülür.
  ///   - Solda konuşmalar: ad, son mesajın başı, saat, okunmamış sayısı; en son yazışılan en üstte.
  ///   - Sağda seçili konuşmanın mesajları (eskiden yeniye) ve yazma kutusu (Ctrl+Enter gönderir).
  ///     "Load earlier messages" eski mesajları 50'şer getirir.
  ///   - New: Chat'te kullanıcı seçilir (var olan yazışma varsa o açılır); kanal ve duyuruda ad, konu ve
  ///     üyeler girilir (TfrmChannelEdit). Members kanalın ayrıntısını açar; yalnızca yönetici değiştirir.
  /// Veri REST'ten okunur (entities/list: channels, messages; entities/save: messages). Anlık olaylar
  /// (TRealtimeClient) yalnızca "yeniden çek" anlamındadır: açık konuşmaya mesaj gelince yeni mesajlar, her
  /// olayda konuşma listesi yeniden okunur. Aynı anda tek istek gider; istek sürerken gelen olay sıraya alınır.
  /// Formun Tag değeri FormID'dir (başlık ve New yetkisi).
  TfrmChat = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    pnlList: TPanel;
    pnlListTools: TPanel;
    btnNew: TButton;
    btnRefresh: TButton;
    edtSearch: TEdit;
    grdChannels: TDrawGrid;
    pnlChat: TPanel;
    pnlChatHeader: TPanel;
    lblChannel: TLabel;
    lblTopic: TLabel;
    btnMembers: TButton;
    pnlOlder: TPanel;
    btnOlder: TButton;
    pnlCompose: TPanel;
    txtMessage: TMemo;
    btnSend: TButton;
    pnlMessages: TPanel;
    grdMessages: TDrawGrid;
    lblEmpty: TLabel;
    procedure FormDestroy(Sender: TObject);
    procedure btnNewClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnMembersClick(Sender: TObject);
    procedure btnOlderClick(Sender: TObject);
    procedure btnSendClick(Sender: TObject);
    procedure edtSearchChange(Sender: TObject);
    procedure grdChannelsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdChannelsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
    procedure grdMessagesDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure pnlListResize(Sender: TObject);
    procedure pnlMessagesResize(Sender: TObject);
    procedure txtMessageKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  strict private
    FBusy: Boolean;
    FChannels: TArray<TChatChannel>;
    /// Seçili konuşmanın numarası (0: seçili konuşma yok).
    FCurrentID: Integer;
    FHasOlder: Boolean;
    FMessages: TArray<TChatMessage>;
    /// İstek sürerken istenen işler; istek bitince sırayla yapılır (RunPending).
    FPendingChannels: Boolean;
    FPendingInitial: Boolean;
    FPendingNewer: Boolean;
    FSelecting: Boolean;
    FSubscription: Integer;
    FView: Integer;
    /// Arama süzgecinden geçen konuşmaların FChannels sırası.
    FVisible: TArray<Integer>;
    procedure ApplyFilter;
    procedure ChannelsLoaded(const AJson: string; const AError: string);
    function CurrentChannel(out AChannel: TChatChannel): Boolean;
    function FirstMessageID: Int64;
    function IndexOfChannel(AChannelID: Integer): Integer;
    function LastMessageID: Int64;
    procedure LayoutMessages;
    procedure LoadChannels;
    procedure LoadMessages(AMode: TChatLoad);
    function MessageHeight(const AMessage: TChatMessage; AWidth: Integer): Integer;
    procedure MessagesLoaded(AChannelID: Integer; AMode: TChatLoad; const AJson: string; const AError: string);
    procedure MessageSent(const AResult: string; const AError: string);
    procedure OpenChannel(AChannelID: Integer);
    procedure RealtimeEvent(const AEvent: TRealtimeEvent);
    procedure RunPending;
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    function ScalePx(AValue: Integer): Integer;
    procedure ScrollToBottom;
    procedure SetBusy(ABusy: Boolean);
    procedure Setup(AView: Integer; AFormID: Integer; const ATitle: string);
    procedure ShowChannelHeader;
    function ShowsSenderName: Boolean;
    procedure UpdateButtons;
  public
    /// Ekranı AParent içine gömülü açar. AView: 1 Chat, 2 Channels, 3 Announcements.
    /// Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu serbest bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AView: Integer; AFormID: Integer;
      const ATitle: string): TfrmChat; static;
    /// Sunucudan yanıt bekleniyor.
    property Busy: Boolean read FBusy;
  end;

implementation

{$R *.dfm}

uses
  System.JSON,
  System.Math,
  System.DateUtils,
  System.Threading,
  System.Generics.Collections,
  uApiClient,
  uAppContext,
  uAppTheme,
  uDesignTokens,
  uIconLibrary,
  uJsonHelper,
  uLiveForms,
  uLocalizer,
  uNavPane,
  uUserGrants,
  fChannelEdit;

const
  // Ekran metinleri (caption kayıtları, 035_workspace_screen_captions.sql)
  C_CAP_LOAD_EARLIER    = 23712;
  C_CAP_LOADING         = 23713;
  C_CAP_NO_CONVERSATION = 23714;
  C_CAP_NO_MESSAGES     = 23715;

  C_ENTITY_CHANNELS = 'channels';
  C_ENTITY_MESSAGES = 'messages';
  C_FIELD_ITEMS     = 'items';
  C_TAKE            = 50;
  C_VIEW_CHAT       = 1;
  C_ROLE_ADMIN      = 2;
  C_ANNOUNCEMENTS   = 3;
  C_MAX_BODY        = 4000;   // CrudMessages ile aynı sınır

  // Ölçüler 96 DPI içindir.
  C_LIST_ICON       = 32;
  C_LIST_PAD        = 12;
  C_LIST_LINE       = 20;
  C_LIST_GAP        = 8;
  C_BADGE_HEIGHT    = 18;
  C_BUBBLE_PAD      = 10;
  C_BUBBLE_MARGIN   = 6;
  C_BUBBLE_SIDE     = 16;
  C_BUBBLE_RADIUS   = 12;
  C_BUBBLE_HEADER   = 16;
  C_BUBBLE_WIDTH_PERCENT = 70;
  C_SMALL_FONT      = 11;

  C_COLOR_BUBBLE_MINE = C_TOKEN_COLOR_ACCENT_BUBBLE;   // Design\tokens.json
  C_COLOR_BADGE_TEXT  = C_TOKEN_COLOR_TEXT_ON_ACCENT;

  C_FORMAT_TIME      = 'hh:nn';
  C_FORMAT_DATE      = 'dd.mm.yyyy';
  C_FORMAT_DATE_TIME = 'dd.mm.yyyy hh:nn';

function ParseDate(const AText: string): TDateTime;
begin
  if not TryISO8601ToDate(AText, Result, False) then
    Result := 0;
end;

// Listede ve mesajda gösterilen zaman: bugünse saat, değilse tarih (AWithTime: tarih + saat).
function ChatTime(ADate: TDateTime; AWithTime: Boolean): string;
begin
  if ADate = 0 then
    Result := ''
  else if IsSameDay(ADate, Now) then
    Result := FormatDateTime(C_FORMAT_TIME, ADate)
  else if AWithTime then
    Result := FormatDateTime(C_FORMAT_DATE_TIME, ADate)
  else
    Result := FormatDateTime(C_FORMAT_DATE, ADate);
end;

{ TfrmChat }

class function TfrmChat.CreateEmbedded(AParent: TWinControl; AView: Integer; AFormID: Integer;
  const ATitle: string): TfrmChat;
begin
  Result := TfrmChat.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(AView, AFormID, ATitle);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

procedure TfrmChat.Setup(AView: Integer; AFormID: Integer; const ATitle: string);
var
  LSelf: TfrmChat;
begin
  FView := AView;
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag := AFormID;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.GlyphButton(btnRefresh, C_GLYPH_REFRESH);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlList, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlListTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlChat, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlChatHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlOlder, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlCompose, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlMessages, C_NAV_COLOR_CONTENT);
  lblTitle.Caption    := ATitle;
  lblInfo.Font.Color  := C_NAV_COLOR_SUBTLE;
  lblTopic.Font.Color := C_NAV_COLOR_SUBTLE;
  lblEmpty.Font.Color := C_NAV_COLOR_SUBTLE;
  btnOlder.Caption    := TLocalizer.Caption(C_CAP_LOAD_EARLIER, 'Load earlier messages');
  txtMessage.MaxLength := C_MAX_BODY;
  grdChannels.Color   := C_NAV_COLOR_CONTENT;
  grdMessages.Color   := C_NAV_COLOR_CONTENT;
  if not TIconLibrary.IsLoaded then
    TIconLibrary.Load;
  pnlListResize(nil);
  ShowChannelHeader;
  LayoutMessages;
  UpdateButtons;
  LSelf := Self;
  FSubscription := TRealtimeClient.Subscribe(
    procedure(const AEvent: TRealtimeEvent)
    begin
      LSelf.RealtimeEvent(AEvent);
    end);
  LoadChannels;
end;

procedure TfrmChat.FormDestroy(Sender: TObject);
begin
  if FSubscription > 0 then
    TRealtimeClient.Unsubscribe(FSubscription);
end;

function TfrmChat.ScalePx(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, 96);
end;

procedure TfrmChat.SetBusy(ABusy: Boolean);
begin
  FBusy := ABusy;
  UpdateButtons;
end;

// Düğmeler: New ekranın Create yetkisine, Send seçili konuşmaya ve yazma hakkına bağlıdır. Duyuruya
// yalnızca yönetici yazar; kapalı konuşmaya yazılmaz.
procedure TfrmChat.UpdateButtons;
var
  LCanWrite: Boolean;
  LChannel: TChatChannel;
begin
  LCanWrite := CurrentChannel(LChannel) and not LChannel.IsClosed and
    ((LChannel.Category <> C_ANNOUNCEMENTS) or (LChannel.MyRole = C_ROLE_ADMIN));
  btnNew.Enabled      := not FBusy and TUserGrants.Can(Integer(Tag), gaCreate);
  btnRefresh.Enabled  := not FBusy;
  btnSend.Enabled     := not FBusy and LCanWrite;
  btnOlder.Enabled    := not FBusy;
  btnMembers.Visible  := (FCurrentID > 0) and (FView <> C_VIEW_CHAT);
  btnMembers.Enabled  := not FBusy;
  pnlCompose.Visible  := LCanWrite;
  pnlOlder.Visible    := FHasOlder and (FCurrentID > 0);
end;

// İş arka planda yapılır; sonuç (metin, hata) ana thread'de ADone'a verilir, ardından sıradaki iş başlar.
procedure TfrmChat.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LSelf: TfrmChat;
  LTicket: Integer;
begin
  LSelf := Self;
  SetBusy(True);
  LTicket := TLiveForms.Ticket(Self);
  TTask.Run(
    procedure
    var
      LError: string;
      LResult: string;
    begin
      LError  := '';
      LResult := '';
      try
        LResult := AWork();
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          // Form yanıt beklenirken serbest kaldıysa sonuç atılır.
          if TLiveForms.IsLive(LTicket) then
          begin
            LSelf.SetBusy(False);
            ADone(LResult, LError);
            LSelf.RunPending;
          end;
        end);
    end);
end;

procedure TfrmChat.RunPending;
begin
  if FBusy then
    Exit;
  if FPendingInitial then
  begin
    FPendingInitial := False;
    LoadMessages(clInitial);
  end
  else if FPendingChannels then
  begin
    FPendingChannels := False;
    LoadChannels;
  end
  else if FPendingNewer then
  begin
    FPendingNewer := False;
    LoadMessages(clNewer);
  end;
end;

// Anlık olay: veri sunucudan yeniden çekilir (olayın kendisi veri taşımaz).
procedure TfrmChat.RealtimeEvent(const AEvent: TRealtimeEvent);
begin
  case AEvent.Kind of
    rekMessage:
      begin
        if AEvent.ChannelID = FCurrentID then
          LoadMessages(clNewer);
        LoadChannels;
      end;
    rekChannel:
      LoadChannels;
    rekConnected:
      begin
        LoadChannels;
        if FCurrentID > 0 then
          LoadMessages(clNewer);
      end;
  end;
end;

{ Konuşmalar }

procedure TfrmChat.LoadChannels;
var
  LClient: THVApiClient;
  LFilter: string;
  LSelf: TfrmChat;
begin
  if FBusy then
  begin
    FPendingChannels := True;
    Exit;
  end;
  LClient := TAppContext.Client;
  LSelf   := Self;
  LFilter := Format('{"Language":"%s","View":%d}', [TLocalizer.Language, FView]);
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_CHANNELS, LFilter);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.ChannelsLoaded(AJson, AError);
    end);
end;

procedure TfrmChat.ChannelsLoaded(const AJson: string; const AError: string);
var
  LChannel: TChatChannel;
  LCount: Integer;
  LIndex: Integer;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LRow: TJSONObject;
begin
  if AError <> '' then
    lblInfo.Caption := AError
  else
  begin
    lblInfo.Caption := '';
    FChannels := nil;
    LJson := TJSONObject.ParseJSONValue(AJson);
    try
      LItems := nil;
      if LJson is TJSONObject then
        LItems := TJsonHelper.Find(TJSONObject(LJson), C_FIELD_ITEMS);
      if LItems is TJSONArray then
      begin
        LCount := TJSONArray(LItems).Count;
        for LIndex := 0 to LCount - 1 do
        begin
          if TJSONArray(LItems).Items[LIndex] is TJSONObject then
          begin
            LRow := TJSONObject(TJSONArray(LItems).Items[LIndex]);
            LChannel := Default(TChatChannel);
            LChannel.ChannelID     := TJsonHelper.Int(LRow, 'ChannelID');
            LChannel.Category      := TJsonHelper.Int(LRow, 'Category');
            LChannel.PeerUserID    := TJsonHelper.Int(LRow, 'PeerUserID');
            LChannel.IconID        := TJsonHelper.Int(LRow, 'IconID');
            LChannel.UnreadCount   := TJsonHelper.Int(LRow, 'UnreadCount');
            LChannel.MyRole        := TJsonHelper.Int(LRow, 'MyRole');
            LChannel.IsClosed      := TJsonHelper.Bool(LRow, 'IsClosed');
            LChannel.LastMessageAt := ParseDate(TJsonHelper.Str(LRow, 'LastMessageAt'));
            LChannel.Name          := TJsonHelper.Str(LRow, 'ChannelName');
            LChannel.Topic         := TJsonHelper.Str(LRow, 'Topic');
            LChannel.LastText      := TJsonHelper.Str(LRow, 'LastText');
            // Açık konuşmanın mesajları ekranda okunuyor: sayaç sıfır gösterilir (okundu bilgisi bir sonraki
            // mesaj okumasında sunucuya yazılır).
            if LChannel.ChannelID = FCurrentID then
              LChannel.UnreadCount := 0;
            FChannels := FChannels + [LChannel];
          end;
        end;
      end;
    finally
      LJson.Free;
    end;
    // Açık konuşma listeden çıktıysa (silindi, üyelikten çıkarıldı) ekran temizlenir.
    if (FCurrentID > 0) and (IndexOfChannel(FCurrentID) < 0) then
      OpenChannel(0);
    ApplyFilter;
    if (FCurrentID = 0) and (Length(FVisible) > 0) then
      OpenChannel(FChannels[FVisible[0]].ChannelID)
    else
      ShowChannelHeader;
  end;
  UpdateButtons;
end;

function TfrmChat.IndexOfChannel(AChannelID: Integer): Integer;
var
  LIndex: Integer;
begin
  Result := -1;
  for LIndex := High(FChannels) downto 0 do
  begin
    if FChannels[LIndex].ChannelID = AChannelID then
      Result := LIndex;
  end;
end;

function TfrmChat.CurrentChannel(out AChannel: TChatChannel): Boolean;
var
  LIndex: Integer;
begin
  LIndex := IndexOfChannel(FCurrentID);
  Result := (FCurrentID > 0) and (LIndex >= 0);
  if Result then
    AChannel := FChannels[LIndex]
  else
    AChannel := Default(TChatChannel);
end;

// Arama: konuşmanın adında ya da konusunda geçenler. Seçili satır korunur.
procedure TfrmChat.ApplyFilter;
var
  LFilter: string;
  LIndex: Integer;
  LRow: Integer;
begin
  LFilter  := AnsiLowerCase(Trim(edtSearch.Text));
  FVisible := nil;
  LRow     := -1;
  for LIndex := 0 to High(FChannels) do
  begin
    if (LFilter = '') or AnsiLowerCase(FChannels[LIndex].Name).Contains(LFilter) or
      AnsiLowerCase(FChannels[LIndex].Topic).Contains(LFilter) then
    begin
      if FChannels[LIndex].ChannelID = FCurrentID then
        LRow := Length(FVisible);
      FVisible := FVisible + [LIndex];
    end;
  end;
  FSelecting := True;
  try
    grdChannels.RowCount := Max(1, Length(FVisible));
    if LRow >= 0 then
      grdChannels.Row := LRow;
  finally
    FSelecting := False;
  end;
  grdChannels.Invalidate;
end;

procedure TfrmChat.edtSearchChange(Sender: TObject);
begin
  ApplyFilter;
end;

procedure TfrmChat.pnlListResize(Sender: TObject);
begin
  grdChannels.DefaultColWidth := Max(1, grdChannels.ClientWidth);
  grdChannels.DefaultRowHeight := ScalePx(2 * C_LIST_PAD + 2 * C_LIST_LINE + 4);
end;

procedure TfrmChat.grdChannelsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
begin
  if FSelecting or (ARow < 0) or (ARow > High(FVisible)) then
    Exit;
  OpenChannel(FChannels[FVisible[ARow]].ChannelID);
end;

// Satır: ikon (yoksa türün simgesi), ad ve saat; altında son mesajın başı ve okunmamış sayısı.
procedure TfrmChat.grdChannelsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LBadge: TRect;
  LCanvas: TCanvas;
  LChannel: TChatChannel;
  LCount: string;
  LGlyph: string;
  LIcon: TRect;
  LLine: TRect;
  LTime: string;
begin
  LCanvas := grdChannels.Canvas;
  LCanvas.Font.Assign(grdChannels.Font);
  LCanvas.Brush.Style := bsSolid;
  LCanvas.Brush.Color := C_NAV_COLOR_CONTENT;
  if (ARow >= 0) and (ARow <= High(FVisible)) then
  begin
    LChannel := FChannels[FVisible[ARow]];
    if LChannel.ChannelID = FCurrentID then
      LCanvas.Brush.Color := C_NAV_COLOR_SELECTED;
    LCanvas.FillRect(ARect);
    LIcon := Rect(0, 0, ScalePx(C_LIST_ICON), ScalePx(C_LIST_ICON));
    LIcon.Offset(ARect.Left + ScalePx(C_LIST_PAD), ARect.Top + (ARect.Height - LIcon.Height) div 2);
    LCanvas.Brush.Style := bsClear;
    if TIconLibrary.IsLoaded and (LChannel.IconID > 0) and (LChannel.IconID < TIconLibrary.Count) then
      TIconLibrary.Collection.Draw(LCanvas, LIcon, LChannel.IconID, True)
    else
    begin
      if LChannel.Category = C_VIEW_CHAT then
        LGlyph := C_GLYPH_CONTACT
      else if LChannel.Category = C_ANNOUNCEMENTS then
        LGlyph := C_GLYPH_LIST
      else
        LGlyph := C_GLYPH_PEOPLE;
      LCanvas.Font.Name   := TNavPane.IconFontName;
      LCanvas.Font.Height := -ScalePx(C_LIST_LINE);
      LCanvas.Font.Color  := C_NAV_COLOR_SUBTLE;
      DrawText(LCanvas.Handle, PChar(LGlyph), Length(LGlyph), LIcon,
        DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
      LCanvas.Font.Assign(grdChannels.Font);
    end;
    // 1. satır: ad (kalın) ve sağda saat
    LLine := Rect(LIcon.Right + ScalePx(C_LIST_GAP), ARect.Top + ScalePx(C_LIST_PAD),
      ARect.Right - ScalePx(C_LIST_PAD), ARect.Top + ScalePx(C_LIST_PAD + C_LIST_LINE));
    LTime := ChatTime(LChannel.LastMessageAt, False);
    LCanvas.Font.Height := -ScalePx(C_SMALL_FONT + 1);
    LCanvas.Font.Color  := C_NAV_COLOR_SUBTLE;
    DrawText(LCanvas.Handle, PChar(LTime), Length(LTime), LLine,
      DT_SINGLELINE or DT_VCENTER or DT_RIGHT or DT_NOPREFIX);
    LLine.Right := LLine.Right - LCanvas.TextWidth(LTime) - ScalePx(C_LIST_GAP);
    LCanvas.Font.Assign(grdChannels.Font);
    LCanvas.Font.Style := [fsBold];
    LCanvas.Font.Color := C_NAV_COLOR_TEXT;
    DrawText(LCanvas.Handle, PChar(LChannel.Name), Length(LChannel.Name), LLine,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
    // 2. satır: son mesaj ve okunmamış sayısı
    LLine := Rect(LLine.Left, LLine.Bottom + 2, ARect.Right - ScalePx(C_LIST_PAD), LLine.Bottom + 2 +
      ScalePx(C_LIST_LINE));
    if LChannel.UnreadCount > 0 then
    begin
      LCount := IntToStr(LChannel.UnreadCount);
      LCanvas.Font.Style  := [fsBold];
      LCanvas.Font.Height := -ScalePx(C_SMALL_FONT);
      LBadge := Rect(0, 0, Max(ScalePx(C_BADGE_HEIGHT), LCanvas.TextWidth(LCount) + ScalePx(C_LIST_GAP)),
        ScalePx(C_BADGE_HEIGHT));
      LBadge.Offset(LLine.Right - LBadge.Width, LLine.Top + (LLine.Height - LBadge.Height) div 2);
      LCanvas.Brush.Style := bsSolid;
      LCanvas.Brush.Color := C_NAV_COLOR_ACCENT;
      LCanvas.Pen.Color   := C_NAV_COLOR_ACCENT;
      LCanvas.RoundRect(LBadge.Left, LBadge.Top, LBadge.Right, LBadge.Bottom, LBadge.Height, LBadge.Height);
      LCanvas.Brush.Style := bsClear;
      LCanvas.Font.Color  := C_COLOR_BADGE_TEXT;
      DrawText(LCanvas.Handle, PChar(LCount), Length(LCount), LBadge,
        DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
      LLine.Right := LBadge.Left - ScalePx(C_LIST_GAP);
    end;
    LCanvas.Font.Assign(grdChannels.Font);
    LCanvas.Font.Color := C_NAV_COLOR_SUBTLE;
    DrawText(LCanvas.Handle, PChar(LChannel.LastText), Length(LChannel.LastText), LLine,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  end
  else
    LCanvas.FillRect(ARect);
end;

{ Mesajlar }

procedure TfrmChat.OpenChannel(AChannelID: Integer);
begin
  FCurrentID := AChannelID;
  FMessages  := nil;
  FHasOlder  := False;
  FPendingNewer := False;
  ShowChannelHeader;
  LayoutMessages;
  UpdateButtons;
  grdChannels.Invalidate;
  if FCurrentID > 0 then
    LoadMessages(clInitial);
end;

procedure TfrmChat.ShowChannelHeader;
var
  LChannel: TChatChannel;
begin
  if CurrentChannel(LChannel) then
  begin
    lblChannel.Caption := LChannel.Name;
    lblTopic.Caption   := LChannel.Topic;
  end
  else
  begin
    lblChannel.Caption := '';
    lblTopic.Caption   := '';
  end;
end;

function TfrmChat.FirstMessageID: Int64;
begin
  if Length(FMessages) = 0 then
    Result := 0
  else
    Result := FMessages[0].MessageID;
end;

function TfrmChat.LastMessageID: Int64;
begin
  if Length(FMessages) = 0 then
    Result := 0
  else
    Result := FMessages[High(FMessages)].MessageID;
end;

// clInitial: son 50 mesaj; clNewer: ekrandaki son mesajdan sonrakiler; clOlder: ilk mesajdan önceki 50.
procedure TfrmChat.LoadMessages(AMode: TChatLoad);
var
  LAfter: Int64;
  LBefore: Int64;
  LChannelID: Integer;
  LClient: THVApiClient;
  LFilter: string;
  LMode: TChatLoad;
  LSelf: TfrmChat;
begin
  if FCurrentID <= 0 then
    Exit;
  LMode := AMode;
  if (LMode = clNewer) and (LastMessageID = 0) then
    LMode := clInitial;
  if FBusy then
  begin
    if LMode = clInitial then
      FPendingInitial := True
    else if LMode = clNewer then
      FPendingNewer := True;
  end
  else
  begin
    LAfter  := 0;
    LBefore := 0;
    if LMode = clNewer then
      LAfter := LastMessageID
    else if LMode = clOlder then
      LBefore := FirstMessageID;
    LChannelID := FCurrentID;
    LClient    := TAppContext.Client;
    LSelf      := Self;
    LFilter    := Format('{"ChannelID":%d,"AfterID":%d,"BeforeID":%d,"Take":%d}',
      [LChannelID, LAfter, LBefore, C_TAKE]);
    RunRequest(
      function: string
      begin
        Result := LClient.EntityList(C_ENTITY_MESSAGES, LFilter);
      end,
      procedure(AJson: string; AError: string)
      begin
        LSelf.MessagesLoaded(LChannelID, LMode, AJson, AError);
      end);
  end;
end;

procedure TfrmChat.MessagesLoaded(AChannelID: Integer; AMode: TChatLoad; const AJson: string;
  const AError: string);
var
  LEvent: TRealtimeEvent;
  LIndex: Integer;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LLast: Int64;
  LMessage: TChatMessage;
  LRow: TJSONObject;
  LRows: TArray<TChatMessage>;
begin
  // Yanıt gelene kadar başka konuşma seçildiyse yanıt yok sayılır.
  if AChannelID <> FCurrentID then
    Exit;
  if AError <> '' then
    lblInfo.Caption := AError
  else
  begin
    LRows := nil;
    LJson := TJSONObject.ParseJSONValue(AJson);
    try
      LItems := nil;
      if LJson is TJSONObject then
        LItems := TJsonHelper.Find(TJSONObject(LJson), C_FIELD_ITEMS);
      if LItems is TJSONArray then
      begin
        for LIndex := 0 to TJSONArray(LItems).Count - 1 do
        begin
          if TJSONArray(LItems).Items[LIndex] is TJSONObject then
          begin
            LRow := TJSONObject(TJSONArray(LItems).Items[LIndex]);
            LMessage := Default(TChatMessage);
            LMessage.MessageID  := StrToInt64Def(TJsonHelper.Str(LRow, 'MessageID'), 0);
            LMessage.SenderID   := TJsonHelper.Int(LRow, 'SenderID');
            LMessage.IsMine     := TJsonHelper.Bool(LRow, 'IsMine');
            LMessage.CreatedAt  := ParseDate(TJsonHelper.Str(LRow, 'CreatedAt'));
            LMessage.SenderName := TJsonHelper.Str(LRow, 'SenderName');
            LMessage.Body       := AdjustLineBreaks(TJsonHelper.Str(LRow, 'Body'), tlbsCRLF);
            LRows := LRows + [LMessage];
          end;
        end;
      end;
    finally
      LJson.Free;
    end;
    case AMode of
      clInitial:
        begin
          FMessages := LRows;
          FHasOlder := Length(LRows) >= C_TAKE;
        end;
      clNewer:
        begin
          // Aynı mesaj iki kez eklenmez (gönderim ve anlık olay aynı mesajı getirebilir).
          LLast := LastMessageID;
          for LMessage in LRows do
          begin
            if LMessage.MessageID > LLast then
              FMessages := FMessages + [LMessage];
          end;
          // Sayfa doluysa arkasında başka yeni mesaj olabilir.
          if Length(LRows) >= C_TAKE then
            FPendingNewer := True;
        end;
      clOlder:
        begin
          FMessages := LRows + FMessages;
          FHasOlder := Length(LRows) >= C_TAKE;
        end;
    end;
    lblInfo.Caption := '';
    LayoutMessages;
    if AMode = clOlder then
      grdMessages.TopRow := Min(Length(LRows), Max(0, grdMessages.RowCount - 1))
    else
    begin
      ScrollToBottom;
      // Sunucu okundu bilgisini yazdı: listedeki sayaç sıfırlanır, başlıktaki gösterge yenilenir.
      LIndex := IndexOfChannel(AChannelID);
      if (LIndex >= 0) and (FChannels[LIndex].UnreadCount > 0) then
      begin
        FChannels[LIndex].UnreadCount := 0;
        grdChannels.Invalidate;
      end;
      LEvent           := Default(TRealtimeEvent);
      LEvent.Kind      := rekRead;
      LEvent.ChannelID := AChannelID;
      TRealtimeClient.Publish(LEvent);
    end;
  end;
  UpdateButtons;
end;

// Başlık satırında gönderenin adı yalnızca kanal ve duyuruda gösterilir (birebir yazışmada gereksiz).
function TfrmChat.ShowsSenderName: Boolean;
begin
  Result := FView <> C_VIEW_CHAT;
end;

// Mesaj satırının yüksekliği: üst / alt boşluk + baloncuk (başlık satırı + metin).
function TfrmChat.MessageHeight(const AMessage: TChatMessage; AWidth: Integer): Integer;
var
  LRect: TRect;
begin
  grdMessages.Canvas.Font.Assign(grdMessages.Font);
  LRect := Rect(0, 0, Max(1, AWidth), 0);
  DrawText(grdMessages.Canvas.Handle, PChar(AMessage.Body), Length(AMessage.Body), LRect,
    DT_CALCRECT or DT_WORDBREAK or DT_EDITCONTROL or DT_NOPREFIX);
  Result := LRect.Height + ScalePx(C_BUBBLE_HEADER) + 2 * ScalePx(C_BUBBLE_PAD) + 2 * ScalePx(C_BUBBLE_MARGIN);
end;

// Satır yükseklikleri metne göre hesaplanır; genişlik değişince yeniden.
procedure TfrmChat.LayoutMessages;
var
  LIndex: Integer;
  LTextWidth: Integer;
begin
  grdMessages.DefaultColWidth := Max(1, grdMessages.ClientWidth);
  LTextWidth := MulDiv(grdMessages.ClientWidth, C_BUBBLE_WIDTH_PERCENT, 100) - 2 * ScalePx(C_BUBBLE_PAD);
  grdMessages.RowCount := Max(1, Length(FMessages));
  if Length(FMessages) = 0 then
    grdMessages.RowHeights[0] := ScalePx(C_LIST_LINE)
  else
  begin
    for LIndex := 0 to High(FMessages) do
      grdMessages.RowHeights[LIndex] := MessageHeight(FMessages[LIndex], LTextWidth);
  end;
  // Grid etiketin üstünü örttüğü için mesaj yokken grid gizlenir, bilgi yazısı görünür.
  grdMessages.Visible := Length(FMessages) > 0;
  lblEmpty.Visible    := Length(FMessages) = 0;
  if FCurrentID = 0 then
    lblEmpty.Caption := TLocalizer.Caption(C_CAP_NO_CONVERSATION, 'Select a conversation or start a new one.')
  else
    lblEmpty.Caption := TLocalizer.Caption(C_CAP_NO_MESSAGES, 'No messages yet.');
  grdMessages.Invalidate;
end;

procedure TfrmChat.ScrollToBottom;
begin
  if Length(FMessages) > 0 then
    grdMessages.Row := High(FMessages);
end;

procedure TfrmChat.pnlMessagesResize(Sender: TObject);
begin
  LayoutMessages;
end;

// Baloncuk: kendi mesajları sağda ve renkli, diğerleri solda ve beyaz; üstte (gönderen) ve saat.
procedure TfrmChat.grdMessagesDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LBubble: TRect;
  LCanvas: TCanvas;
  LHeader: string;
  LMessage: TChatMessage;
  LRadius: Integer;
  LText: TRect;
  LTextWidth: Integer;
  LWidth: Integer;
begin
  LCanvas := grdMessages.Canvas;
  LCanvas.Font.Assign(grdMessages.Font);
  LCanvas.Brush.Style := bsSolid;
  LCanvas.Brush.Color := C_NAV_COLOR_CONTENT;
  LCanvas.FillRect(ARect);
  if (ARow >= 0) and (ARow <= High(FMessages)) then
  begin
    LMessage   := FMessages[ARow];
    LTextWidth := MulDiv(grdMessages.ClientWidth, C_BUBBLE_WIDTH_PERCENT, 100) - 2 * ScalePx(C_BUBBLE_PAD);
    LText      := Rect(0, 0, Max(1, LTextWidth), 0);
    DrawText(LCanvas.Handle, PChar(LMessage.Body), Length(LMessage.Body), LText,
      DT_CALCRECT or DT_WORDBREAK or DT_EDITCONTROL or DT_NOPREFIX);
    LHeader := ChatTime(LMessage.CreatedAt, True);
    if ShowsSenderName and not LMessage.IsMine and (LMessage.SenderName <> '') then
      LHeader := LMessage.SenderName + '  ' + LHeader;
    LCanvas.Font.Height := -ScalePx(C_SMALL_FONT);
    LWidth := Max(LText.Width, LCanvas.TextWidth(LHeader)) + 2 * ScalePx(C_BUBBLE_PAD);
    LBubble := Rect(0, 0, LWidth, ARect.Height - 2 * ScalePx(C_BUBBLE_MARGIN));
    if LMessage.IsMine then
      LBubble.Offset(ARect.Right - ScalePx(C_BUBBLE_SIDE) - LWidth, ARect.Top + ScalePx(C_BUBBLE_MARGIN))
    else
      LBubble.Offset(ARect.Left + ScalePx(C_BUBBLE_SIDE), ARect.Top + ScalePx(C_BUBBLE_MARGIN));
    LRadius := ScalePx(C_BUBBLE_RADIUS);
    if LMessage.IsMine then
    begin
      LCanvas.Brush.Color := C_COLOR_BUBBLE_MINE;
      LCanvas.Pen.Color   := C_COLOR_BUBBLE_MINE;
    end
    else
    begin
      LCanvas.Brush.Color := C_NAV_COLOR_CARD;
      LCanvas.Pen.Color   := C_NAV_COLOR_BORDER;
    end;
    LCanvas.RoundRect(LBubble.Left, LBubble.Top, LBubble.Right, LBubble.Bottom, LRadius, LRadius);
    LCanvas.Brush.Style := bsClear;
    // Başlık satırı
    LText := Rect(LBubble.Left + ScalePx(C_BUBBLE_PAD), LBubble.Top + ScalePx(C_BUBBLE_PAD) div 2,
      LBubble.Right - ScalePx(C_BUBBLE_PAD), LBubble.Top + ScalePx(C_BUBBLE_PAD) div 2 + ScalePx(C_BUBBLE_HEADER));
    LCanvas.Font.Color := C_NAV_COLOR_SUBTLE;
    DrawText(LCanvas.Handle, PChar(LHeader), Length(LHeader), LText,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
    // Metin
    LCanvas.Font.Assign(grdMessages.Font);
    LCanvas.Font.Color := C_NAV_COLOR_TEXT;
    LText := Rect(LBubble.Left + ScalePx(C_BUBBLE_PAD), LText.Bottom + ScalePx(C_BUBBLE_PAD) div 2,
      LBubble.Right - ScalePx(C_BUBBLE_PAD), LBubble.Bottom - ScalePx(C_BUBBLE_PAD) div 2);
    DrawText(LCanvas.Handle, PChar(LMessage.Body), Length(LMessage.Body), LText,
      DT_WORDBREAK or DT_EDITCONTROL or DT_NOPREFIX);
  end;
end;

procedure TfrmChat.btnOlderClick(Sender: TObject);
begin
  LoadMessages(clOlder);
end;

{ Gönderme }

procedure TfrmChat.txtMessageKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and (ssCtrl in Shift) then
  begin
    Key := 0;
    if btnSend.Enabled then
      btnSendClick(btnSend);
  end;
end;

procedure TfrmChat.btnSendClick(Sender: TObject);
var
  LBody: string;
  LClient: THVApiClient;
  LData: string;
  LJson: TJSONObject;
  LSelf: TfrmChat;
begin
  LBody := Trim(txtMessage.Text);
  if (LBody = '') or FBusy or (FCurrentID <= 0) then
    Exit;
  LJson := TJSONObject.Create;
  try
    LJson.AddPair('ChannelID', TJSONNumber.Create(FCurrentID));
    LJson.AddPair('Body', LBody);
    LJson.AddPair('ReplyToID', TJSONNumber.Create(0));
    LData := LJson.ToJSON;
  finally
    LJson.Free;
  end;
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(C_ENTITY_MESSAGES, 0, LData));
    end,
    procedure(AResult: string; AError: string)
    begin
      LSelf.MessageSent(AResult, AError);
    end);
end;

// Gönderildi: kutu temizlenir, yeni mesajlar ve liste (son mesaj, sıra) yeniden okunur. Hata olursa metin
// kutuda kalır.
procedure TfrmChat.MessageSent(const AResult: string; const AError: string);
begin
  if AError <> '' then
    lblInfo.Caption := AError
  else
  begin
    txtMessage.Clear;
    FPendingNewer    := True;
    FPendingChannels := True;
  end;
  if txtMessage.CanFocus then
    txtMessage.SetFocus;
end;

{ Konuşma açma ve ayrıntı }

procedure TfrmChat.btnRefreshClick(Sender: TObject);
begin
  LoadChannels;
  if FCurrentID > 0 then
    LoadMessages(clNewer);
end;

// Chat: kullanıcı seçilir; iki kişi arasında yazışma varsa sunucu onu döndürür. Kanal / duyuru: ad, konu ve
// üyeler girilir. Açılan konuşma seçilir.
procedure TfrmChat.btnNewClick(Sender: TObject);
var
  LChannelID: Integer;
begin
  if FBusy then
    Exit;
  LChannelID := TfrmChannelEdit.Execute(FView, 0, Integer(Tag));
  if LChannelID > 0 then
  begin
    FCurrentID := 0;
    OpenChannel(LChannelID);
    LoadChannels;
  end;
end;

procedure TfrmChat.btnMembersClick(Sender: TObject);
begin
  if FBusy or (FCurrentID <= 0) then
    Exit;
  if TfrmChannelEdit.Execute(FView, FCurrentID, Integer(Tag)) > 0 then
    LoadChannels;
end;

end.
