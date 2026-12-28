unit TestBookingDocument;

interface

uses
  DUnitX.TestFramework,
  uBookingDocument;

type
  /// Kaydetme belgesi (uBookingDocument): yalnızca değişen alanlar gider, kopya yeni kayıttır.
  [TestFixture]
  TBookingDocumentTests = class
  strict private
    FDocument: TBookingDocument;
    procedure LoadCard(ACopy: Boolean; const AGuests: string = '');
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ActionBody_HasOnlyOwnFields;
    [Test]
    procedure ChangedRoom_SendsOnlyChangedFields;
    [Test]
    procedure ClearedChoice_IsSentAsZero;
    [Test]
    procedure ClearedDate_IsFound;
    [Test]
    procedure Copy_DropsNumbersAndManualPrice;
    [Test]
    procedure Flag_IsSentAsNumber;
    [Test]
    procedure GuestsNotRead_AreNotSent;
    [Test]
    procedure LoadedCard_HasNoChanges;
    [Test]
    procedure NumberList_RefusesText;
    [Test]
    procedure NewBooking_KeepsItsRequestID;
    [Test]
    procedure RewrittenGuest_IsNotAChange;
    [Test]
    procedure ZeroPrice_IsSent;
  end;

implementation

uses
  System.JSON,
  System.SysUtils;

const
  C_TODAY  = '2026-12-28';
  C_CARD   = '{"bookingID":10,"rowVersion":77,"operatorID":5,"voucher":"V1","soldDate":"2026-03-01",' +
    '"marketID":8,"status":2,' +
    '"rooms":[{"bookingRoomID":21,"hotelID":3,"roomID":4,"boardID":6,"arrivalDate":"2026-05-01",' +
    '"departureDate":"2026-05-08","adult":2,"adultAges":"","childAges":"","isHoneymoon":true,"guestNos":[1],' +
    '"specialID":15141,"invoicingID":15404,"status":2},{"bookingRoomID":22,' +
    '"hotelID":3,"roomID":4,"arrivalDate":"2026-05-01",' +
    '"departureDate":"2026-05-08","adult":2,"guestNos":[],"status":3}],' +
    '"guestNames":[{"guestNo":1,"guestType":1,"titleID":0,"firstName":"TEST","lastName":"GUEST","age":40}],' +
    '"flights":[]}';
  C_GUESTS = '{"bookingID":10,"guests":[{"guestNo":1,"guestType":1,"firstName":"TEST","lastName":"GUEST"}]}';

procedure TBookingDocumentTests.Setup;
begin
  FDocument := TBookingDocument.Create;
end;

procedure TBookingDocumentTests.TearDown;
begin
  FreeAndNil(FDocument);
end;

procedure TBookingDocumentTests.LoadCard(ACopy: Boolean; const AGuests: string);
begin
  FDocument.LoadCard(C_CARD, AGuests, ACopy, C_TODAY);
end;

procedure TBookingDocumentTests.LoadedCard_HasNoChanges;
begin
  LoadCard(False, C_GUESTS);
  Assert.IsFalse(FDocument.HasChanges);
  Assert.AreEqual(1, Integer(FDocument.Rooms.Count), 'cancelled room is not loaded');
  Assert.AreEqual('{"rowVersion":77}', FDocument.SaveJson(0, '', ''));
end;

procedure TBookingDocumentTests.ChangedRoom_SendsOnlyChangedFields;
begin
  LoadCard(False);
  TBookingDocument.SetField(FDocument.Rooms[0], 'departureDate', TJSONString.Create('2026-05-09'));
  Assert.IsTrue(FDocument.HasChanges);
  Assert.AreEqual('{"rowVersion":77,"rooms":[{"departureDate":"2026-05-09","bookingRoomID":21}],"reasonID":14952,' +
    '"notes":"late"}', FDocument.SaveJson(14952, ' late ', ''));
end;

// Pencerede '-' seçilen alan 0 olur: gönderilmezse sunucu eski değeri korur.
procedure TBookingDocumentTests.ClearedChoice_IsSentAsZero;
begin
  LoadCard(False);
  TBookingDocument.SetField(FDocument.Header, 'marketID', TJSONNumber.Create(0));
  // Kayıtta zaten boş olan alan değişiklik değildir.
  TBookingDocument.SetField(FDocument.Header, 'countryID', TJSONNumber.Create(0));
  TBookingDocument.SetField(FDocument.Rooms[0], 'specialID', TJSONNumber.Create(0));
  TBookingDocument.SetField(FDocument.Rooms[0], 'invoicingID', TJSONNumber.Create(0));
  TBookingDocument.SetField(FDocument.Rooms[0], 'sellingCurrencyID', TJSONNumber.Create(0));
  Assert.IsTrue(FDocument.HasChanges);
  Assert.AreEqual('{"marketID":0,"rowVersion":77,"rooms":[{"specialID":0,"invoicingID":0,"bookingRoomID":21}]}',
    FDocument.SaveJson(0, '', ''));
end;

procedure TBookingDocumentTests.ClearedDate_IsFound;
begin
  LoadCard(False);
  Assert.IsFalse(FDocument.HasClearedDate);
  TBookingDocument.SetField(FDocument.Rooms[0], 'departureDate', nil);
  Assert.IsTrue(FDocument.HasClearedDate, 'departure');
  LoadCard(False);
  TBookingDocument.SetField(FDocument.Header, 'soldDate', nil);
  Assert.IsTrue(FDocument.HasClearedDate, 'sales');
  LoadCard(True);
  Assert.IsFalse(FDocument.HasClearedDate, 'copy');
end;

// Yanıt gelmeyince yinelenen kayıt aynı numarayla gider; her yeni belgenin numarası ayrıdır.
procedure TBookingDocumentTests.NewBooking_KeepsItsRequestID;
var
  LFirst: string;
begin
  FDocument.StartNew(C_TODAY);
  LFirst := FDocument.SaveJson(0, '', '');
  Assert.IsTrue(LFirst.Contains('"requestID":"'), LFirst);
  Assert.AreEqual(0, LFirst.LastIndexOf('{'), 'the number has no braces');
  Assert.AreEqual(LFirst, FDocument.SaveJson(0, '', ''));
  FDocument.StartNew(C_TODAY);
  Assert.AreNotEqual(LFirst, FDocument.SaveJson(0, '', ''));
  LoadCard(False);
  Assert.IsFalse(FDocument.SaveJson(0, '', '').Contains('requestID'));
end;

procedure TBookingDocumentTests.ZeroPrice_IsSent;
begin
  LoadCard(False);
  TBookingDocument.SetField(FDocument.Rooms[0], 'sellingAmount', TJSONNumber.Create(0));
  Assert.IsTrue(FDocument.SaveJson(0, '', '').Contains('"sellingAmount":0'));
end;

procedure TBookingDocumentTests.Flag_IsSentAsNumber;
begin
  LoadCard(True);
  Assert.IsTrue(FDocument.SaveJson(0, '', '').Contains('"isHoneymoon":1'));
end;

procedure TBookingDocumentTests.GuestsNotRead_AreNotSent;
begin
  LoadCard(False);
  Assert.IsFalse(FDocument.GuestsLoaded);
  FDocument.Guests.Clear;
  Assert.IsFalse(FDocument.SaveJson(0, '', '').Contains('guests'));
end;

// Alanların sırası değişmiş ama değerleri aynı kalmış misafir listesi gönderilmez.
procedure TBookingDocumentTests.RewrittenGuest_IsNotAChange;
begin
  LoadCard(False, C_GUESTS);
  TBookingDocument.SetField(FDocument.Guests[0], 'guestNo', TJSONNumber.Create(1));
  TBookingDocument.SetField(FDocument.Guests[0], 'titleID', TJSONNumber.Create(0));
  Assert.IsFalse(FDocument.HasChanges);
  Assert.AreEqual('{"rowVersion":77}', FDocument.SaveJson(0, '', ''));
  // Yaş 0 (bebek) boştan farklıdır; seçilmemiş numara (0) yazılmaz.
  TBookingDocument.SetField(FDocument.Guests[0], 'age', TJSONNumber.Create(0));
  Assert.IsTrue(FDocument.HasChanges);
  Assert.IsTrue(FDocument.SaveJson(0, '', '').Contains('"age":0'));
  Assert.IsFalse(FDocument.SaveJson(0, '', '').Contains('titleID'));
end;

procedure TBookingDocumentTests.Copy_DropsNumbersAndManualPrice;
var
  LText: string;
begin
  LoadCard(True, C_GUESTS);
  Assert.IsTrue(FDocument.HasChanges);
  LText := FDocument.SaveJson(0, '', '');
  Assert.IsFalse(LText.Contains('bookingRoomID'), LText);
  Assert.IsFalse(LText.Contains('rowVersion'), LText);
  Assert.IsFalse(LText.Contains('voucher'), LText);
  Assert.IsTrue(LText.Contains('"soldDate":"' + C_TODAY + '"'), LText);
  Assert.IsTrue(LText.Contains('"status":1'), LText);
  Assert.IsTrue(LText.Contains('"guests":['), LText);
end;

procedure TBookingDocumentTests.NumberList_RefusesText;
var
  LList: TJSONArray;
begin
  LList := TBookingDocument.NumberList('1, 2');
  try
    Assert.AreEqual('[1,2]', LList.ToJSON);
    Assert.AreEqual('1, 2', TBookingDocument.NumberText(LList));
  finally
    LList.Free;
  end;
  Assert.IsNull(TBookingDocument.NumberList('1, x'));
end;

procedure TBookingDocumentTests.ActionBody_HasOnlyOwnFields;
var
  LInput: TBookingActionInput;
  LTarget: TBookingTarget;
begin
  LTarget.BookingID    := 10;
  LTarget.RowVersion   := 77;
  LTarget.RoomIDs      := [21, 22];
  LInput               := Default(TBookingActionInput);
  LInput.PenaltyNights := C_NOT_GIVEN;
  LInput.ReasonID      := 14952;
  Assert.AreEqual('{"rowVersion":77,"notes":"","bookingRoomIDs":[21,22]}',
    TBookingActions.BodyJson(baLock, LTarget, LInput));
  Assert.AreEqual('{"rowVersion":77,"notes":"","reasonID":14952,"bookingRoomIDs":[21,22]}',
    TBookingActions.BodyJson(baCancel, LTarget, LInput));
  Assert.AreEqual('{"rowVersion":77,"notes":"","status":1}', TBookingActions.BodyJson(baConfirm, LTarget, LInput));
  Assert.AreEqual('cancel', TBookingActions.PathOf(baCancel));
  Assert.AreEqual('', TBookingActions.PathOf(baConfirm));
end;

initialization
  TDUnitX.RegisterTestFixture(TBookingDocumentTests);

end.
