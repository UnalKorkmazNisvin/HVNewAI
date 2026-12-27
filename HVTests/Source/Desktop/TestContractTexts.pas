unit TestContractTexts;

interface

uses
  DUnitX.TestFramework;

type
  /// Kontrat ekranının ortak hücre metinleri (uContractTexts).
  [TestFixture]
  TContractTextsTests = class
  private
    function DatesOf(APeriodID: Integer): string;
  public
    [Test]
    procedure DayMonthText_EmptyDate_IsEmpty;
    [Test]
    procedure PeriodDatesText_SamePrice_ListsAllDates;
    [Test]
    procedure PeriodDatesText_SinglePeriod_IsOneRange;
    [Test]
    procedure PeriodDatesText_UnknownPeriod_IsEmpty;
  end;

implementation

uses
  System.Generics.Collections,
  System.JSON,
  uContractTexts;

const
  C_PERIOD_G       = 7;
  C_PERIOD_H       = 8;
  C_PERIOD_UNKNOWN = 99;

// Üç dönem: G, H ve fiyatını H'den alan ikinci H.
function TContractTextsTests.DatesOf(APeriodID: Integer): string;
var
  LPeriods: TObjectList<TJSONObject>;
begin
  LPeriods := TObjectList<TJSONObject>.Create(True);
  try
    LPeriods.Add(TJSONObject.ParseJSONValue(
      '{"PeriodID":7,"MainPeriodID":0,"DateFrom":"2027-06-01","DateTo":"2027-06-04"}') as TJSONObject);
    LPeriods.Add(TJSONObject.ParseJSONValue(
      '{"PeriodID":8,"MainPeriodID":0,"DateFrom":"2027-06-05","DateTo":"2027-06-06"}') as TJSONObject);
    LPeriods.Add(TJSONObject.ParseJSONValue(
      '{"PeriodID":9,"MainPeriodID":8,"DateFrom":"2027-06-10","DateTo":"2027-06-13"}') as TJSONObject);
    Result := PeriodDatesText(LPeriods, APeriodID);
  finally
    LPeriods.Free;
  end;
end;

procedure TContractTextsTests.DayMonthText_EmptyDate_IsEmpty;
begin
  Assert.AreEqual('', DayMonthText(''));
end;

procedure TContractTextsTests.PeriodDatesText_SamePrice_ListsAllDates;
begin
  Assert.AreEqual('05.06 - 06.06' + sLineBreak + '10.06 - 13.06', DatesOf(C_PERIOD_H));
end;

procedure TContractTextsTests.PeriodDatesText_SinglePeriod_IsOneRange;
begin
  Assert.AreEqual('01.06 - 04.06', DatesOf(C_PERIOD_G));
end;

procedure TContractTextsTests.PeriodDatesText_UnknownPeriod_IsEmpty;
begin
  Assert.AreEqual('', DatesOf(C_PERIOD_UNKNOWN));
end;

initialization
  TDUnitX.RegisterTestFixture(TContractTextsTests);

end.
