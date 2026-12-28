unit uBookingUi;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  uBookingTexts,
  uFieldPanel,
  uViewState;

const
  C_FORM_BOOKINGS      = 10292;   // Reservations
  C_FORM_BOOKING_ENTRY = 10294;   // Reservation Entry: kartın ve bütün yazma işlemlerinin yetkisi

type
  /// Arka plan işinin sonucu; AError boşsa başarılıdır, AState hatanın türüdür.
  TBookingDone = reference to procedure(const AResult: string; const AError: string; AState: TViewState);

  /// Rezervasyon pencerelerinin ortak işleri: sunucu isteği ve seçim listelerinin kutulara çevrilmesi.
  TBookingUi = class
  public
    /// AWork arka planda, ADone ana thread'de çalışır. Çağıran form yanıt gelene kadar kapanmamalı ya da ADone'da
    /// yaşadığını denetlemelidir.
    class procedure Run(const AWork: TFunc<string>; const ADone: TBookingDone); static;
    /// ANone doluysa ilk satır 0 numaralı odur (ör. "All", "None").
    class function FieldChoices(const AChoices: TBookingChoices; const AKind: string; AByCode: Boolean;
      const ANone: string = ''): TArray<TFieldChoice>; static;
    /// Yalnızca kod görünür (dövizler).
    class function CodeChoices(const AChoices: TBookingChoices; const AKind: string;
      const ANone: string): TArray<TFieldChoice>; static;
    class function StatusChoices(const AStatuses: TArray<Integer>; const ANone: string = ''): TArray<TFieldChoice>;
      static;
    class function YesNoChoices: TArray<TFieldChoice>; static;
    /// Bit kolonu true / false, tinyint kolonu 1 / 0 gelir.
    class function Flag(ARow: TJSONObject; const AField: string): Boolean; static;
    class function YesNo(ARow: TJSONObject; const AField: string): string; static;
    /// "1.234,50 EUR"; tutar yoksa boş.
    class function Money(ARow: TJSONObject; const AField: string; const AChoices: TBookingChoices;
      const ACurrencyField: string): string; static;
    /// Seçim listesi isteği (Sql\132); AHotelID verilirse otelin odaları.
    class function ChoicesFilter(AHotelID: Integer): string; static;
    /// AObject'in AName dizisindeki nesneler; dizi yoksa boş. Nesneler AObject'indir.
    class function Items(AObject: TJSONObject; const AName: string): TArray<TJSONObject>; static;
    /// Pencereyi ana pencerenin ekranındaki kullanılabilir alana sığdırır ve ana pencereye ortalar. İlk çağrı pencere
    /// gösterilmeden önce yapılır; OnShow içinde yalnızca boyu ve yeri düzeltir.
    class procedure FitForm(AForm: TForm); static;
    /// Kaydırma kutusundaki gövdeyi boyutlandırır: içerik sığıyorsa gövde kutuyu doldurur, sığmıyorsa sekmedeki tabloya
    /// en az üç satır kalacak kadar uzar ve kutu kayar. AFixedHeight, tablo dışındaki parçaların yüksekliğidir.
    class procedure SizeBody(ABody: TPanel; AFixedHeight: Integer); static;
    /// Görünür denetimleri soldan sağa dizer; sığmayan alt satıra geçer ve panel uzar.
    class procedure WrapRow(APanel: TPanel; const AControls: TArray<TControl>); static;
  end;

const
  C_ENTITY_BOOKINGS        = 'bookings';
  C_ENTITY_BOOKING_CHANGES = 'bookingchanges';
  C_ENTITY_BOOKING_CHOICES = 'bookingchoices';
  C_ENTITY_BOOKING_CONFIRMATIONS = 'bookingroomconfirmations';
  C_ENTITY_CONFIRMATION_LIST     = 'bookingconfirmations';

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.Math,
  System.Threading,
  System.Types,
  uJsonHelper,
  uLocalizer;

const
  C_CAP_YES = 10002;   // Yes
  C_CAP_NO  = 10003;   // No
  C_FLAG_ON = 1;
  C_NO_ID   = 0;

  C_BASE_PPI   = 96;
  C_ROW_MARGIN = 12;
  C_ROW_GAP    = 6;
  C_ROW_TOP    = 7;

  C_TAB_HEIGHT      = 34;    // sekme başlıkları ve kenarları
  C_MIN_GRID_HEIGHT = 108;   // başlık ve üç satır

class procedure TBookingUi.Run(const AWork: TFunc<string>; const ADone: TBookingDone);
begin
  TTask.Run(
    procedure
    var
      LError: string;
      LResult: string;
      LState: TViewState;
    begin
      LError  := '';
      LResult := '';
      LState  := vsData;
      try
        LResult := AWork();
      except
        on E: Exception do
        begin
          LError := E.Message;
          LState := TViewStates.OfException(E);
        end;
      end;
      TThread.Queue(nil,
        procedure
        begin
          ADone(LResult, LError, LState);
        end);
    end);
end;

class function TBookingUi.FieldChoices(const AChoices: TBookingChoices; const AKind: string; AByCode: Boolean;
  const ANone: string): TArray<TFieldChoice>;
var
  LIndex: Integer;
  LItems: TArray<TBookingChoice>;
begin
  LItems := AChoices.OfKind(AKind);
  SetLength(Result, Length(LItems));
  for LIndex := 0 to High(LItems) do
  begin
    if AByCode and (LItems[LIndex].Code <> '') then
      Result[LIndex] := TFieldChoice.Create(LItems[LIndex].ID,
        Format('%s - %s', [LItems[LIndex].Code, LItems[LIndex].Name]))
    else
      Result[LIndex] := TFieldChoice.Create(LItems[LIndex].ID, LItems[LIndex].Name);
  end;
  if ANone <> '' then
    Result := TArray<TFieldChoice>.Create(TFieldChoice.Create(C_NO_ID, ANone)) + Result;
end;

class function TBookingUi.CodeChoices(const AChoices: TBookingChoices; const AKind: string;
  const ANone: string): TArray<TFieldChoice>;
var
  LItem: TBookingChoice;
begin
  Result := [TFieldChoice.Create(C_NO_ID, ANone)];
  for LItem in AChoices.OfKind(AKind) do
    Result := Result + [TFieldChoice.Create(LItem.ID, LItem.Code)];
end;

class function TBookingUi.StatusChoices(const AStatuses: TArray<Integer>; const ANone: string): TArray<TFieldChoice>;
var
  LStatus: Integer;
begin
  Result := nil;
  if ANone <> '' then
    Result := [TFieldChoice.Create(C_NO_ID, ANone)];
  for LStatus in AStatuses do
    Result := Result + [TFieldChoice.Create(LStatus, TBookingTexts.StatusText(LStatus))];
end;

class function TBookingUi.YesNoChoices: TArray<TFieldChoice>;
begin
  Result := [TFieldChoice.Create(0, TLocalizer.Caption(C_CAP_NO, 'No')),
    TFieldChoice.Create(C_FLAG_ON, TLocalizer.Caption(C_CAP_YES, 'Yes'))];
end;

class function TBookingUi.Flag(ARow: TJSONObject; const AField: string): Boolean;
begin
  Result := (TJsonHelper.Int(ARow, AField) = C_FLAG_ON) or TJsonHelper.Bool(ARow, AField);
end;

class function TBookingUi.YesNo(ARow: TJSONObject; const AField: string): string;
begin
  if Flag(ARow, AField) then
    Result := TLocalizer.Caption(C_CAP_YES, 'Yes')
  else
    Result := '';
end;

class function TBookingUi.Money(ARow: TJSONObject; const AField: string; const AChoices: TBookingChoices;
  const ACurrencyField: string): string;
begin
  Result := TBookingTexts.Amount(ARow, AField);
  if Result <> '' then
    Result := Trim(Result + ' ' + AChoices.CodeOf(C_KIND_CURRENCY, TJsonHelper.Int(ARow, ACurrencyField)));
end;

class function TBookingUi.ChoicesFilter(AHotelID: Integer): string;
begin
  Result := Format('{"Language":"%s","HotelID":%d}', [TLocalizer.Language, AHotelID]);
end;

class function TBookingUi.Items(AObject: TJSONObject; const AName: string): TArray<TJSONObject>;
var
  LIndex: Integer;
  LList: TJSONValue;
begin
  Result := nil;
  if AObject = nil then
    Exit;
  LList := TJsonHelper.Find(AObject, AName);
  if LList is TJSONArray then
  begin
    SetLength(Result, TJSONArray(LList).Count);
    for LIndex := 0 to High(Result) do
      Result[LIndex] := TJSONArray(LList).Items[LIndex] as TJSONObject;
  end;
end;

class procedure TBookingUi.FitForm(AForm: TForm);
var
  LArea: TRect;
  LCenter: TPoint;
begin
  LArea   := Screen.WorkAreaRect;
  LCenter := LArea.CenterPoint;
  if Application.MainForm <> nil then
  begin
    LArea   := Application.MainForm.Monitor.WorkareaRect;
    LCenter := Application.MainForm.BoundsRect.CenterPoint;
  end;
  // poMainFormCenter, kenara dayalı ana pencerede formu ekrandan taşırır.
  // Position pencereyi yeniden yaratır; OnShow içinde yaratılırsa VCL EInvalidOperation verir.
  if not (fsShowing in AForm.FormState) then
    AForm.Position := poDesigned;
  AForm.Width  := Min(AForm.Width, LArea.Width);
  AForm.Height := Min(AForm.Height, LArea.Height);
  AForm.Left   := Max(LArea.Left, Min(LCenter.X - AForm.Width div 2, LArea.Right - AForm.Width));
  AForm.Top    := Max(LArea.Top, Min(LCenter.Y - AForm.Height div 2, LArea.Bottom - AForm.Height));
end;

class procedure TBookingUi.SizeBody(ABody: TPanel; AFixedHeight: Integer);
begin
  ABody.Height := Max(ABody.Parent.ClientHeight,
    AFixedHeight + MulDiv(C_TAB_HEIGHT + C_MIN_GRID_HEIGHT, ABody.CurrentPPI, C_BASE_PPI));
end;

class procedure TBookingUi.WrapRow(APanel: TPanel; const AControls: TArray<TControl>);
var
  LControl: TControl;
  LLeft: Integer;
  LMargin: Integer;
  LRowHeight: Integer;
  LTop: Integer;
begin
  LMargin    := MulDiv(C_ROW_MARGIN, APanel.CurrentPPI, C_BASE_PPI);
  LLeft      := LMargin;
  LTop       := MulDiv(C_ROW_TOP, APanel.CurrentPPI, C_BASE_PPI);
  LRowHeight := 0;
  for LControl in AControls do
    LRowHeight := Max(LRowHeight, LControl.Height);
  for LControl in AControls do
  begin
    if LControl.Visible then
    begin
      if (LLeft > LMargin) and (LLeft + LControl.Width > APanel.ClientWidth - LMargin) then
      begin
        LLeft := LMargin;
        Inc(LTop, LRowHeight + MulDiv(C_ROW_GAP, APanel.CurrentPPI, C_BASE_PPI));
      end;
      LControl.SetBounds(LLeft, LTop + (LRowHeight - LControl.Height) div 2, LControl.Width, LControl.Height);
      Inc(LLeft, LControl.Width + MulDiv(C_ROW_GAP, APanel.CurrentPPI, C_BASE_PPI));
    end;
  end;
  APanel.Height := LTop + LRowHeight + MulDiv(C_ROW_TOP, APanel.CurrentPPI, C_BASE_PPI);
end;

end.
