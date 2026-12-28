unit fNotifications;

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
  /// Listede bir bildirim ([workspace].[GetNotificationsList]).
  TNotificationItem = record
    NotificationID: Integer;
    /// 2 ajanda ([Events]), 3 iş ([Tasks]).
    SourceType: Integer;
    SourceID: Integer;
    /// Ajanda: 1 hatırlatma. İş: 1 size atandı, 2 açtığınız iş tamamlandı.
    Kind: Integer;
    /// Kaynak kaydın ekranı (TaskView / EventView); 0: kayıt silinmiş ya da artık görülemiyor.
    View: Integer;
    IsRead: Boolean;
    CreatedAt: TDateTime;
    OccursAt: TDateTime;
    Title: string;
    SenderName: string;
  end;

  /// Bildirim ekranı (Workspace > Notifications, form 10211). Modülün sağ tarafına gömülür.
  ///   - Liste en yeni bildirim en üstte: türün simgesi, kaydın başlığı, açıklama (hatırlatma / atayan /
  ///     tamamlayan) ve zaman. Okunmamış satır kalın yazılır ve solunda işaret vardır.
  ///   - Çift tık (ya da Enter) kaynak kaydı kendi giriş formunda açar ve bildirimi okundu yapar.
  ///   - "Mark all as read" bütün bildirimleri okundu yapar; "Unread only" listeyi süzer.
  /// Veri REST'ten okunur (entities/list: notifications; entities/save: notifications, Id > 0 tek bildirim,
  /// Id = 0 hepsi okundu). Anlık olay (rekNotification) yalnızca "yeniden çek" anlamındadır. Okuma sonrası
  /// rekRead yayılır: başlıktaki zil göstergesi yenilenir. Aynı anda tek istek gider.
  /// Formun Tag değeri FormID'dir (başlık ve yetki).
  TfrmNotifications = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblInfo: TLabel;
    pnlTools: TPanel;
    btnRefresh: TButton;
    btnMarkAll: TButton;
    chkUnread: TCheckBox;
    pnlList: TPanel;
    grdItems: TDrawGrid;
    lblEmpty: TLabel;
    procedure FormDestroy(Sender: TObject);
    procedure btnMarkAllClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure chkUnreadClick(Sender: TObject);
    procedure grdItemsDblClick(Sender: TObject);
    procedure grdItemsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdItemsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure grdItemsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
    procedure pnlListResize(Sender: TObject);
  strict private
    FBusy: Boolean;
    FItems: TArray<TNotificationItem>;
    /// İstek sürerken gelen olay: istek bitince liste yeniden okunur.
    FPendingLoad: Boolean;
    FSubscription: Integer;
    procedure ItemsLoaded(const AJson: string; const AError: string);
    procedure LoadItems;
    procedure MarkRead(ANotificationID: Integer);
    procedure OpenItem(ARow: Integer);
    procedure OpenSource(const AItem: TNotificationItem);
    procedure PublishRead;
    procedure RealtimeEvent(const AEvent: TRealtimeEvent);
    procedure RunPending;
    procedure RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
    function ScalePx(AValue: Integer): Integer;
    procedure SetBusy(ABusy: Boolean);
    procedure Setup(AFormID: Integer; const ATitle: string);
    procedure ShowItems;
    function SubText(const AItem: TNotificationItem): string;
    function UnreadCount: Integer;
    procedure UpdateButtons;
  public
    /// Ekranı AParent içine gömülü açar. Dönen formun sahibi AParent'tır; çağıran, Busy True iken formu
    /// serbest bırakmamalıdır.
    class function CreateEmbedded(AParent: TWinControl; AFormID: Integer;
      const ATitle: string): TfrmNotifications; static;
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
  uFormPages,
  uJsonHelper,
  uLiveForms,
  uLocalizer,
  uNavPane,
  uUserGrants,
  fEventEdit,
  fTaskEdit;

const
  C_ENTITY_NOTIFICATIONS = 'notifications';
  C_ENTITY_EVENTS        = 'events';
  C_ENTITY_TASKS         = 'tasks';
  C_FIELD_ITEMS          = 'items';
  C_TYPE_FIELD           = 'View';   // iş ve ajanda tanımlarının TypeFilter alanı (uEntityDefs)
  C_TAKE                 = 100;
  C_MARK_ALL_ID          = 0;        // CrudNotifications: CREATE = hepsi okundu

  // SourceType ve Kind değerleri (034_workspace_notifications.sql)
  C_SOURCE_EVENTS        = 2;
  C_SOURCE_TASKS         = 3;
  C_KIND_TASK_ASSIGNED   = 1;
  C_KIND_TASK_COMPLETED  = 2;

  C_GLYPH_EVENT          = #$E787;   // Segoe "Calendar"
  C_GLYPH_TASK           = #$E73E;   // Segoe "CheckMark"

  // Ölçüler 96 DPI içindir.
  C_ROW_PAD     = 12;
  C_ROW_LINE    = 20;
  C_ROW_GAP     = 8;
  C_ROW_ICON    = 32;
  C_DOT_SIZE    = 8;
  C_SMALL_FONT  = 11;

  // Ekran metinleri (caption kayıtları, 035_workspace_screen_captions.sql). Mark all as read (23704) ve
  // Unread only (23705) bileşenlerin Tag değeridir.
  C_CAP_EMPTY       = 23706;
  C_CAP_UNREAD      = 23707;
  C_CAP_REMINDER    = 23708;
  C_CAP_ASSIGNED    = 23709;
  C_CAP_COMPLETED   = 23710;
  C_CAP_UNAVAILABLE = 23711;
  C_CAP_LOADING     = 23713;

  C_FORMAT_TIME      = 'hh:nn';
  C_FORMAT_DATE_TIME = 'dd.mm.yyyy hh:nn';

function ParseDate(const AText: string): TDateTime;
begin
  if not TryISO8601ToDate(AText, Result, False) then
    Result := 0;
end;

// Satırdaki zaman: bugünse saat, değilse tarih ve saat.
function ItemTime(ADate: TDateTime): string;
begin
  if ADate = 0 then
    Result := ''
  else if IsSameDay(ADate, Now) then
    Result := FormatDateTime(C_FORMAT_TIME, ADate)
  else
    Result := FormatDateTime(C_FORMAT_DATE_TIME, ADate);
end;

{ TfrmNotifications }

class function TfrmNotifications.CreateEmbedded(AParent: TWinControl; AFormID: Integer;
  const ATitle: string): TfrmNotifications;
begin
  Result := TfrmNotifications.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.Setup(AFormID, ATitle);
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

procedure TfrmNotifications.Setup(AFormID: Integer; const ATitle: string);
var
  LSelf: TfrmNotifications;
begin
  // Tag = FormID: başlık ve yetki bu numaradan gelir.
  Tag := AFormID;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.GlyphButton(btnRefresh, C_GLYPH_REFRESH);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlTools, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlList, C_NAV_COLOR_CONTENT);
  lblTitle.Caption    := ATitle;
  lblInfo.Font.Color  := C_NAV_COLOR_SUBTLE;
  lblEmpty.Font.Color := C_NAV_COLOR_SUBTLE;
  lblEmpty.Caption    := TLocalizer.Caption(C_CAP_EMPTY, 'No notifications.');
  grdItems.Color      := C_NAV_COLOR_CONTENT;
  pnlListResize(nil);
  ShowItems;
  LSelf := Self;
  FSubscription := TRealtimeClient.Subscribe(
    procedure(const AEvent: TRealtimeEvent)
    begin
      LSelf.RealtimeEvent(AEvent);
    end);
  LoadItems;
end;

procedure TfrmNotifications.FormDestroy(Sender: TObject);
begin
  if FSubscription > 0 then
    TRealtimeClient.Unsubscribe(FSubscription);
end;

function TfrmNotifications.ScalePx(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, 96);
end;

procedure TfrmNotifications.SetBusy(ABusy: Boolean);
begin
  FBusy := ABusy;
  UpdateButtons;
end;

procedure TfrmNotifications.UpdateButtons;
begin
  btnRefresh.Enabled := not FBusy;
  btnMarkAll.Enabled := not FBusy and (UnreadCount > 0);
  chkUnread.Enabled  := not FBusy;
end;

function TfrmNotifications.UnreadCount: Integer;
var
  LItem: TNotificationItem;
begin
  Result := 0;
  for LItem in FItems do
  begin
    if not LItem.IsRead then
      Inc(Result);
  end;
end;

// İş arka planda yapılır; sonuç (metin, hata) ana thread'de ADone'a verilir, ardından bekleyen iş başlar.
procedure TfrmNotifications.RunRequest(const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LSelf: TfrmNotifications;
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

procedure TfrmNotifications.RunPending;
begin
  if FBusy or not FPendingLoad then
    Exit;
  FPendingLoad := False;
  LoadItems;
end;

// Anlık olay: liste sunucudan yeniden çekilir (olay veri taşımaz). rekRead bu ekranın kendi yayınıdır.
procedure TfrmNotifications.RealtimeEvent(const AEvent: TRealtimeEvent);
begin
  if AEvent.Kind in [rekNotification, rekConnected] then
    LoadItems;
end;

// Zil göstergesi (fMain) okunmamış sayısını yeniden okur.
procedure TfrmNotifications.PublishRead;
var
  LEvent: TRealtimeEvent;
begin
  LEvent      := Default(TRealtimeEvent);
  LEvent.Kind := rekRead;
  TRealtimeClient.Publish(LEvent);
end;

{ Liste }

procedure TfrmNotifications.LoadItems;
var
  LClient: THVApiClient;
  LFilter: string;
  LSelf: TfrmNotifications;
begin
  if FBusy then
  begin
    FPendingLoad := True;
    Exit;
  end;
  LClient := TAppContext.Client;
  LSelf   := Self;
  LFilter := Format('{"UnreadOnly":%s,"Take":%d}', [BoolToStr(chkUnread.Checked, True).ToLower, C_TAKE]);
  lblInfo.Caption := TLocalizer.Caption(C_CAP_LOADING, 'Loading...');
  RunRequest(
    function: string
    begin
      Result := LClient.EntityList(C_ENTITY_NOTIFICATIONS, LFilter);
    end,
    procedure(AJson: string; AError: string)
    begin
      LSelf.ItemsLoaded(AJson, AError);
    end);
end;

procedure TfrmNotifications.ItemsLoaded(const AJson: string; const AError: string);
var
  LIndex: Integer;
  LItem: TNotificationItem;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LRow: TJSONObject;
begin
  if AError <> '' then
    lblInfo.Caption := AError
  else
  begin
    FItems := nil;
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
            LItem := Default(TNotificationItem);
            LItem.NotificationID := TJsonHelper.Int(LRow, 'NotificationID');
            LItem.SourceType     := TJsonHelper.Int(LRow, 'SourceType');
            LItem.SourceID       := TJsonHelper.Int(LRow, 'SourceID');
            LItem.Kind           := TJsonHelper.Int(LRow, 'Kind');
            LItem.View           := TJsonHelper.Int(LRow, 'View');
            LItem.IsRead         := TJsonHelper.Bool(LRow, 'IsRead');
            LItem.CreatedAt      := ParseDate(TJsonHelper.Str(LRow, 'CreatedAt'));
            LItem.OccursAt       := ParseDate(TJsonHelper.Str(LRow, 'OccursAt'));
            LItem.Title          := TJsonHelper.Str(LRow, 'Title');
            LItem.SenderName     := TJsonHelper.Str(LRow, 'SenderName');
            FItems := FItems + [LItem];
          end;
        end;
      end;
    finally
      LJson.Free;
    end;
    ShowItems;
  end;
  UpdateButtons;
end;

procedure TfrmNotifications.ShowItems;
var
  LUnread: Integer;
begin
  grdItems.RowCount := Max(1, Length(FItems));
  grdItems.Invalidate;
  // Etiket, ızgaranın arkasında kalır (pencereli kontrol): liste boşken ızgara gizlenir.
  grdItems.Visible := Length(FItems) > 0;
  lblEmpty.Visible := not grdItems.Visible;
  LUnread := UnreadCount;
  if LUnread > 0 then
    lblInfo.Caption := Format(TLocalizer.Caption(C_CAP_UNREAD, '%d unread'), [LUnread])
  else
    lblInfo.Caption := '';
end;

procedure TfrmNotifications.pnlListResize(Sender: TObject);
begin
  grdItems.DefaultColWidth  := Max(1, grdItems.ClientWidth);
  grdItems.DefaultRowHeight := ScalePx(2 * C_ROW_PAD + 2 * C_ROW_LINE + 4);
end;

procedure TfrmNotifications.btnRefreshClick(Sender: TObject);
begin
  LoadItems;
end;

procedure TfrmNotifications.chkUnreadClick(Sender: TObject);
begin
  LoadItems;
end;

procedure TfrmNotifications.grdItemsSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
begin
  grdItems.Invalidate;
end;

// Satırın ikinci satırı: hatırlatmada başlangıç zamanı, işte atayan ya da tamamlayan.
function TfrmNotifications.SubText(const AItem: TNotificationItem): string;
begin
  if AItem.SourceType = C_SOURCE_EVENTS then
    Result := Format(TLocalizer.Caption(C_CAP_REMINDER, 'Reminder, starts %s'),
      [FormatDateTime(C_FORMAT_DATE_TIME, AItem.OccursAt)])
  else if AItem.Kind = C_KIND_TASK_ASSIGNED then
    Result := Format(TLocalizer.Caption(C_CAP_ASSIGNED, 'Assigned to you by %s'), [AItem.SenderName])
  else if AItem.Kind = C_KIND_TASK_COMPLETED then
    Result := Format(TLocalizer.Caption(C_CAP_COMPLETED, 'Completed by %s'), [AItem.SenderName])
  else
    Result := '';
end;

// Satır: okunmamış işareti, türün simgesi, başlık ve zaman; altında açıklama.
procedure TfrmNotifications.grdItemsDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LCanvas: TCanvas;
  LDot: TRect;
  LGlyph: string;
  LIcon: TRect;
  LItem: TNotificationItem;
  LLine: TRect;
  LText: string;
  LTime: string;
begin
  LCanvas := grdItems.Canvas;
  LCanvas.Font.Assign(grdItems.Font);
  LCanvas.Brush.Style := bsSolid;
  LCanvas.Brush.Color := C_NAV_COLOR_CONTENT;
  if (ARow >= 0) and (ARow <= High(FItems)) then
  begin
    LItem := FItems[ARow];
    if ARow = grdItems.Row then
      LCanvas.Brush.Color := C_NAV_COLOR_SELECTED;
    LCanvas.FillRect(ARect);
    // Okunmamış işareti
    if not LItem.IsRead then
    begin
      LDot := Rect(0, 0, ScalePx(C_DOT_SIZE), ScalePx(C_DOT_SIZE));
      LDot.Offset(ARect.Left + ScalePx(C_ROW_PAD) div 2 - LDot.Width div 2 + ScalePx(2),
        ARect.Top + (ARect.Height - LDot.Height) div 2);
      LCanvas.Brush.Color := C_NAV_COLOR_ACCENT;
      LCanvas.Pen.Color   := C_NAV_COLOR_ACCENT;
      LCanvas.Ellipse(LDot);
    end;
    // Türün simgesi
    if LItem.SourceType = C_SOURCE_EVENTS then
      LGlyph := C_GLYPH_EVENT
    else
      LGlyph := C_GLYPH_TASK;
    LIcon := Rect(0, 0, ScalePx(C_ROW_ICON), ScalePx(C_ROW_ICON));
    LIcon.Offset(ARect.Left + ScalePx(C_ROW_PAD + C_ROW_GAP), ARect.Top + (ARect.Height - LIcon.Height) div 2);
    LCanvas.Brush.Style := bsClear;
    LCanvas.Font.Name   := TNavPane.IconFontName;
    LCanvas.Font.Height := -ScalePx(C_ROW_LINE);
    LCanvas.Font.Color  := C_NAV_COLOR_SUBTLE;
    DrawText(LCanvas.Handle, PChar(LGlyph), Length(LGlyph), LIcon,
      DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
    // 1. satır: başlık (okunmamışsa kalın) ve sağda zaman
    LLine := Rect(LIcon.Right + ScalePx(C_ROW_GAP), ARect.Top + ScalePx(C_ROW_PAD),
      ARect.Right - ScalePx(C_ROW_PAD), ARect.Top + ScalePx(C_ROW_PAD + C_ROW_LINE));
    LTime := ItemTime(LItem.CreatedAt);
    LCanvas.Font.Assign(grdItems.Font);
    LCanvas.Font.Height := -ScalePx(C_SMALL_FONT + 1);
    LCanvas.Font.Color  := C_NAV_COLOR_SUBTLE;
    DrawText(LCanvas.Handle, PChar(LTime), Length(LTime), LLine,
      DT_SINGLELINE or DT_VCENTER or DT_RIGHT or DT_NOPREFIX);
    LLine.Right := LLine.Right - LCanvas.TextWidth(LTime) - ScalePx(C_ROW_GAP);
    LCanvas.Font.Assign(grdItems.Font);
    if not LItem.IsRead then
      LCanvas.Font.Style := [fsBold];
    LCanvas.Font.Color := C_NAV_COLOR_TEXT;
    DrawText(LCanvas.Handle, PChar(LItem.Title), Length(LItem.Title), LLine,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
    // 2. satır: açıklama
    LLine := Rect(LLine.Left, LLine.Bottom + 2, ARect.Right - ScalePx(C_ROW_PAD),
      LLine.Bottom + 2 + ScalePx(C_ROW_LINE));
    LText := SubText(LItem);
    LCanvas.Font.Assign(grdItems.Font);
    LCanvas.Font.Color := C_NAV_COLOR_SUBTLE;
    DrawText(LCanvas.Handle, PChar(LText), Length(LText), LLine,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  end
  else
    LCanvas.FillRect(ARect);
end;

{ Okuma ve açma }

procedure TfrmNotifications.grdItemsDblClick(Sender: TObject);
begin
  OpenItem(grdItems.Row);
end;

procedure TfrmNotifications.grdItemsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    OpenItem(grdItems.Row);
  end;
end;

// Kaynak kayıt açılır (giriş formu modaldır); bildirim okunmamışsa form kapanınca okundu yapılır.
procedure TfrmNotifications.OpenItem(ARow: Integer);
var
  LItem: TNotificationItem;
begin
  if FBusy or (ARow < 0) or (ARow > High(FItems)) then
    Exit;
  LItem := FItems[ARow];
  OpenSource(LItem);
  if not LItem.IsRead then
    MarkRead(LItem.NotificationID);
end;

// Kaydın ekranı (View) ve form numarası TFormPages'ten bulunur; ekran açılamıyorsa (kayıt silinmiş, artık
// görülemiyor ya da form yetkisi yok) bilgi yazılır.
procedure TfrmNotifications.OpenSource(const AItem: TNotificationItem);
var
  LEntity: string;
  LFound: Boolean;
  LPage: TFormPage;
begin
  LPage := Default(TFormPage);
  if AItem.SourceType = C_SOURCE_EVENTS then
    LEntity := C_ENTITY_EVENTS
  else
    LEntity := C_ENTITY_TASKS;
  LFound := (AItem.View > 0) and (AItem.SourceType in [C_SOURCE_EVENTS, C_SOURCE_TASKS]) and
    TFormPages.TryFindEntity(LEntity, AItem.View, LPage) and TUserGrants.CanOpen(LPage.FormID);
  if not LFound then
    lblInfo.Caption := TLocalizer.Caption(C_CAP_UNAVAILABLE, 'This record is no longer available.')
  else if AItem.SourceType = C_SOURCE_EVENTS then
    TfrmEventEdit.EditRecord(AItem.SourceID, LPage.FormID, C_TYPE_FIELD, AItem.View,
      TLocalizer.FormTitle(LPage.FormID, ''))
  else
    TfrmTaskEdit.EditRecord(AItem.SourceID, LPage.FormID, C_TYPE_FIELD, AItem.View,
      TLocalizer.FormTitle(LPage.FormID, ''));
end;

procedure TfrmNotifications.MarkRead(ANotificationID: Integer);
var
  LClient: THVApiClient;
  LSelf: TfrmNotifications;
begin
  LClient := TAppContext.Client;
  LSelf   := Self;
  RunRequest(
    function: string
    begin
      Result := IntToStr(LClient.EntitySave(C_ENTITY_NOTIFICATIONS, ANotificationID, '{}'));
    end,
    procedure(AResult: string; AError: string)
    begin
      if AError <> '' then
        LSelf.lblInfo.Caption := AError
      else
      begin
        LSelf.PublishRead;
        LSelf.FPendingLoad := True;
      end;
    end);
end;

procedure TfrmNotifications.btnMarkAllClick(Sender: TObject);
begin
  if FBusy then
    Exit;
  MarkRead(C_MARK_ALL_ID);
end;

end.
