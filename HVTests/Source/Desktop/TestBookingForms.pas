unit TestBookingForms;

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.ExtCtrls,
  Vcl.Forms,
  fBookingConfirmations,
  DUnitX.TestFramework;

type
  /// Rezervasyon pencerelerinin gerçekten açılışı: OnShow içindeki hatayı VCL kendisi yakalayıp bildirir, çağırana
  /// iletmez; bu yüzden Application.OnException dinlenir. Pencereler ekranda kısa süre görünür ve kendileri kapanır.
  /// Oturum açılmadığı için sunucuya istek gitmez: pencere "oturum yok" durumunu gösterir.
  [TestFixture]
  [Category('Ui')]
  TBookingFormsTests = class
  strict private
    FBodyScrolls: Boolean;
    FErrors: TStringList;
    FFooterFits: Boolean;
    FGridRows: Integer;
    FHeight: Integer;
    FOldException: TExceptionEvent;
    FSeen: string;
    FStateFits: Boolean;
    FTicks: Integer;
    FTimer: TTimer;
    FWidth: Integer;
    class function ModalForm: TCustomForm; static;
    procedure HandleException(Sender: TObject; AError: Exception);
    procedure Measure(AForm: TCustomForm);
    procedure MeasureState(AForm: TfrmBookingConfirmations);
    procedure OpenCard(AWidth: Integer; AHeight: Integer);
    procedure Tick(Sender: TObject);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure Card_Opens;
    /// 1366x768 ekranda %150 ölçekte pencereye kalan yer yaklaşık 911x485'tir (96 DPI'ya göre).
    [Test]
    [TestCase('Laptop150', '911,485')]
    [TestCase('Smallest', '700,460')]
    procedure Card_LeavesRoomForRooms(AWidth: Integer; AHeight: Integer);
    [Test]
    procedure Confirmations_Opens;
    /// Dar pencerede süzgeç iki satırdır; hata paneli onun üstüne gelmemeli.
    [Test]
    [TestCase('Narrow', '800,640')]
    [TestCase('Smallest', '700,420')]
    procedure Confirmations_KeepsFilterVisible(AWidth: Integer; AHeight: Integer);
    [Test]
    procedure Edit_Opens;
  end;

implementation

uses
  Winapi.Windows,
  System.UITypes,
  Vcl.Controls,
  fBooking,
  fBookingEdit,
  uAppContext,
  uBookingTexts,
  uFieldPanel,
  uStatePanel,
  uUserGrants;

const
  C_BASE_PPI        = 96;
  C_BOOKING_ID      = 1;
  C_INTERVAL_MS     = 40;
  C_TICK_RESIZE     = 2;
  C_TICK_MEASURE    = 4;
  C_TICK_FORCE      = 250;   // 10 sn: kapanmayan pencere testi kilitlemesin
  C_MIN_ROWS        = 3;
  C_GRANTS          = '{"items":[[10294,1013,1,2,10442,0,0]]}';   // Reservation Entry, Update

procedure TBookingFormsTests.Setup;
begin
  FSeen        := '';
  FTicks       := 0;
  FWidth       := 0;
  FHeight      := 0;
  FGridRows    := 0;
  FFooterFits  := False;
  FBodyScrolls := False;
  FStateFits   := False;
  FErrors      := TStringList.Create;
  TAppContext.Initialize;
  TUserGrants.LoadFromJson(C_GRANTS);
  FOldException           := Application.OnException;
  Application.OnException := HandleException;
  FTimer          := TTimer.Create(nil);
  FTimer.Interval := C_INTERVAL_MS;
  FTimer.OnTimer  := Tick;
end;

procedure TBookingFormsTests.TearDown;
begin
  FreeAndNil(FTimer);
  Application.OnException := FOldException;
  TUserGrants.Clear;
  TAppContext.Finalize;
  FreeAndNil(FErrors);
end;

procedure TBookingFormsTests.HandleException(Sender: TObject; AError: Exception);
begin
  FErrors.Add(Format('%s: %s', [AError.ClassName, AError.Message]));
end;

class function TBookingFormsTests.ModalForm: TCustomForm;
var
  LIndex: Integer;
begin
  Result := nil;
  for LIndex := 0 to Screen.CustomFormCount - 1 do
  begin
    if (Result = nil) and (fsModal in Screen.CustomForms[LIndex].FormState) then
      Result := Screen.CustomForms[LIndex];
  end;
end;

procedure TBookingFormsTests.Measure(AForm: TCustomForm);
var
  LCard: TfrmBooking;
begin
  FSeen := AForm.ClassName;
  if AForm is TfrmBooking then
  begin
    LCard        := TfrmBooking(AForm);
    FGridRows    := LCard.grdRooms.Height div LCard.grdRooms.DefaultRowHeight;
    FFooterFits  := (LCard.pnlFooter.Top >= 0) and
      (LCard.pnlFooter.Top + LCard.btnClose.Top + LCard.btnClose.Height <= LCard.ClientHeight);
    FBodyScrolls := LCard.pnlBody.Height > LCard.sbxBody.ClientHeight;
  end
  else if AForm is TfrmBookingConfirmations then
    MeasureState(TfrmBookingConfirmations(AForm));
end;

// Oturum olmadığı için panel açıktır: tablonun içinde ve süzgecin altında kalmalıdır.
procedure TBookingFormsTests.MeasureState(AForm: TfrmBookingConfirmations);
var
  LFilterBottom: Integer;
  LIndex: Integer;
  LState: TControl;
begin
  LFilterBottom := 0;
  LState        := nil;
  for LIndex := 0 to AForm.ControlCount - 1 do
  begin
    if AForm.Controls[LIndex] is TFieldPanel then
      LFilterBottom := AForm.Controls[LIndex].Top + AForm.Controls[LIndex].Height
    else if AForm.Controls[LIndex] is TStatePanel then
      LState := AForm.Controls[LIndex];
  end;
  FStateFits := (LState <> nil) and LState.Visible and (LFilterBottom > 0) and (LState.Top >= LFilterBottom) and
    (LState.Top >= AForm.grdList.Top) and
    (LState.Top + LState.Height <= AForm.grdList.Top + AForm.grdList.Height);
end;

// Pencere açıldıktan sonra boyu verilir, ölçülür ve kapatılır. İstek sürerken pencere kapanmayı reddeder; yinelenir.
procedure TBookingFormsTests.Tick(Sender: TObject);
var
  LForm: TCustomForm;
begin
  LForm := ModalForm;
  if LForm = nil then
    Exit;
  Inc(FTicks);
  if (FTicks = C_TICK_RESIZE) and (FWidth > 0) then
    LForm.SetBounds(LForm.Left, LForm.Top, MulDiv(FWidth, LForm.CurrentPPI, C_BASE_PPI),
      MulDiv(FHeight, LForm.CurrentPPI, C_BASE_PPI));
  if FTicks = C_TICK_MEASURE then
    Measure(LForm);
  if FTicks = C_TICK_FORCE then
  begin
    FErrors.Add('The window did not close');
    TForm(LForm).OnCloseQuery := nil;
  end;
  if FTicks >= C_TICK_MEASURE then
    LForm.ModalResult := mrCancel;
end;

procedure TBookingFormsTests.OpenCard(AWidth: Integer; AHeight: Integer);
begin
  FWidth  := AWidth;
  FHeight := AHeight;
  Assert.IsFalse(TfrmBooking.Execute(C_BOOKING_ID, Default(TBookingChoices)));
  Assert.AreEqual('', Trim(FErrors.Text));
  Assert.AreEqual('TfrmBooking', FSeen);
  Assert.IsTrue(FFooterFits, 'The footer buttons are not visible');
  Assert.IsTrue(FGridRows >= C_MIN_ROWS, Format('The room table has %d rows of space', [FGridRows]));
end;

procedure TBookingFormsTests.Card_Opens;
begin
  OpenCard(0, 0);
end;

procedure TBookingFormsTests.Card_LeavesRoomForRooms(AWidth: Integer; AHeight: Integer);
begin
  OpenCard(AWidth, AHeight);
  Assert.IsTrue(FBodyScrolls, 'The card does not scroll');
end;

procedure TBookingFormsTests.Confirmations_Opens;
begin
  TfrmBookingConfirmations.Execute(Default(TBookingChoices));
  Assert.AreEqual('', Trim(FErrors.Text));
  Assert.AreEqual('TfrmBookingConfirmations', FSeen);
end;

procedure TBookingFormsTests.Confirmations_KeepsFilterVisible(AWidth: Integer; AHeight: Integer);
begin
  FWidth  := AWidth;
  FHeight := AHeight;
  Confirmations_Opens;
  Assert.IsTrue(FStateFits, 'The state panel covers the filter');
end;

procedure TBookingFormsTests.Edit_Opens;
begin
  Assert.AreEqual(0, TfrmBookingEdit.Execute(C_BOOKING_ID, False, Default(TBookingChoices)));
  Assert.AreEqual('', Trim(FErrors.Text));
  Assert.AreEqual('TfrmBookingEdit', FSeen);
end;

initialization
  TDUnitX.RegisterTestFixture(TBookingFormsTests);

end.
