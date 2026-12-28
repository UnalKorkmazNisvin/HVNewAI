unit TestNumberText;

interface

uses
  DUnitX.TestFramework;

type
  /// Kullanıcının yazdığı sayı (uNumberText): iki türlü okunabilen metin sessizce okunmaz.
  [TestFixture]
  TNumberTextTests = class
  public
    [Test]
    [TestCase('Whole', '1500|1500', '|')]
    [TestCase('Point', '12.5|12.5', '|')]
    [TestCase('Comma', '12,50|12.5', '|')]
    [TestCase('Turkish', '1.234,56|1234.56', '|')]
    [TestCase('English', '1,234.56|1234.56', '|')]
    [TestCase('TurkishThreeDecimals', '1.500,125|1500.125', '|')]
    [TestCase('TwoGroups', '1.234.567|1234567', '|')]
    [TestCase('ZeroWhole', '0.125|0.125', '|')]
    [TestCase('NoWhole', '.5|0.5', '|')]
    [TestCase('NoFraction', '5,|5', '|')]
    [TestCase('FourDigitWhole', '1500.250|1500.25', '|')]
    [TestCase('FourDecimals', '1.5000|1.5', '|')]
    [TestCase('Negative', '-2,5|-2.5', '|')]
    procedure TryParse_Reads(const AText: string; const AExpected: string);
    [Test]
    [TestCase('Ambiguous', '1.500', '|')]
    [TestCase('AmbiguousComma', '1,500', '|')]
    [TestCase('AmbiguousLong', ' 125.000 ', '|')]
    [TestCase('AmbiguousNegative', '-1.500', '|')]
    [TestCase('Separator', '.', '|')]
    [TestCase('Text', '12x', '|')]
    [TestCase('Exponent', '1e3', '|')]
    [TestCase('BadGroup', '1.50,25', '|')]
    [TestCase('BadGroups', '12.34.567', '|')]
    [TestCase('TwoDecimals', '1.234,5,6', '|')]
    procedure TryParse_Refuses(const AText: string);
    [Test]
    procedure EntryText_IsReadBack;
    [Test]
    procedure ErrorText_SaysHowToWrite;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  uNumberText;

procedure TNumberTextTests.TryParse_Reads(const AText: string; const AExpected: string);
var
  LValue: Double;
begin
  Assert.IsTrue(TNumberText.TryParse(AText, LValue), AText);
  Assert.AreEqual(AExpected, FloatToStr(LValue, TFormatSettings.Invariant));
end;

procedure TNumberTextTests.TryParse_Refuses(const AText: string);
var
  LValue: Double;
begin
  Assert.IsFalse(TNumberText.TryParse(AText, LValue), AText);
end;

// Kayıttaki 1.125 kutuda olduğu gibi dursaydı, dokunulmadan kaydedilen kayıt reddedilirdi.
procedure TNumberTextTests.EntryText_IsReadBack;
var
  LText: string;
  LValue: Double;
begin
  for LText in TArray<string>.Create('1.125', '125.000', '2.60', '1500.250', '0.125', '-36.885') do
  begin
    Assert.IsTrue(TNumberText.TryParse(TNumberText.EntryText(LText), LValue), LText);
    Assert.IsTrue(SameValue(StrToFloat(LText, TFormatSettings.Invariant), LValue, 0.000001), LText);
  end;
  Assert.AreEqual('2.60', TNumberText.EntryText('2.60'));
end;

procedure TNumberTextTests.ErrorText_SaysHowToWrite;
var
  LText: string;
begin
  LText := TNumberText.ErrorText('1.500', 'other');
  Assert.IsTrue(LText.Contains('1500'), LText);
  Assert.IsTrue(LText.Contains('1.5000'), LText);
  Assert.AreEqual('other', TNumberText.ErrorText('12x', 'other'));
  Assert.AreEqual('other', TNumberText.ErrorText('', 'other'));
end;

initialization
  TDUnitX.RegisterTestFixture(TNumberTextTests);

end.
