unit TestFieldPanel;

interface

uses
  Vcl.Controls,
  Vcl.Forms,
  DUnitX.TestFramework,
  uDateField,
  uFieldPanel;

type
  /// TFieldPanel'in dar pencerede ikinci satıra geçince yanındaki tabloyu da kaydırması. Pencere ekranda kısa süre
  /// görünür.
  [TestFixture]
  [Category('Ui')]
  TFieldPanelTests = class
  strict private
    FForm: TForm;
    FNeighbor: TWinControl;
    FPanel: TFieldPanel;
    procedure Build(AAlign: TAlign);
    procedure Resize(AWidth: Integer);
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TopPanel_PushesNeighborWhenItWraps;
    [Test]
    procedure BottomPanel_PushesNeighborWhenItWraps;
    [Test]
    procedure DateField_IsPickerAndCanBeEmpty;
    [Test]
    procedure DateText_FollowsSystemFormat;
  end;

implementation

uses
  Winapi.Windows,
  System.JSON,
  System.SysUtils,
  Vcl.ExtCtrls,
  uDateText;

const
  C_BASE_PPI    = 96;
  C_FIELD_COUNT = 4;
  C_FIELD_WIDTH = 150;
  C_FORM_HEIGHT = 400;
  C_WIDE        = 900;
  C_NARROW      = 400;

procedure TFieldPanelTests.Build(AAlign: TAlign);
var
  LIndex: Integer;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Height     := MulDiv(C_FORM_HEIGHT, FForm.CurrentPPI, C_BASE_PPI);
  FForm.Width      := MulDiv(C_WIDE, FForm.CurrentPPI, C_BASE_PPI);
  FNeighbor        := TPanel.Create(FForm);
  FNeighbor.Parent := FForm;
  FNeighbor.Align  := alClient;
  FForm.HandleNeeded;
  FPanel := TFieldPanel.CreateIn(FForm, FForm, AAlign, nil);
  for LIndex := 1 to C_FIELD_COUNT do
    FPanel.Add('Field' + IntToStr(LIndex), 'Field', fkText, C_FIELD_WIDTH);
  FPanel.Arrange;
  FForm.Show;
  Application.ProcessMessages;
end;

procedure TFieldPanelTests.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TFieldPanelTests.Resize(AWidth: Integer);
begin
  FForm.Width := MulDiv(AWidth, FForm.CurrentPPI, C_BASE_PPI);
  Application.ProcessMessages;
end;

procedure TFieldPanelTests.TopPanel_PushesNeighborWhenItWraps;
var
  LHeight: Integer;
begin
  Build(alTop);
  LHeight := FPanel.Height;
  Resize(C_NARROW);
  Assert.IsTrue(FPanel.Height > LHeight, 'The fields did not wrap');
  Assert.AreEqual<Integer>(FPanel.Top + FPanel.Height, FNeighbor.Top);
  Resize(C_WIDE);
  Assert.AreEqual<Integer>(LHeight, FPanel.Height);
  Assert.AreEqual<Integer>(FPanel.Top + FPanel.Height, FNeighbor.Top);
end;

procedure TFieldPanelTests.BottomPanel_PushesNeighborWhenItWraps;
var
  LHeight: Integer;
begin
  Build(alBottom);
  LHeight := FPanel.Height;
  Resize(C_NARROW);
  Assert.IsTrue(FPanel.Height > LHeight, 'The fields did not wrap');
  Assert.AreEqual<Integer>(FPanel.Top, FNeighbor.Top + FNeighbor.Height);
  Assert.AreEqual<Integer>(FForm.ClientHeight, FPanel.Top + FPanel.Height);
end;

// Tarih alanı takvimli kutudur; boşsa null, doluysa yyyy-mm-dd gider.
procedure TFieldPanelTests.DateField_IsPickerAndCanBeEmpty;
var
  LBody: TJSONObject;
  LIndex: Integer;
  LPickers: Integer;
begin
  FForm := TForm.CreateNew(nil);
  FForm.HandleNeeded;
  FPanel := TFieldPanel.CreateIn(FForm, FForm, alTop, nil);
  FPanel.Add('Day', 'Day', fkDate, C_FIELD_WIDTH);
  FPanel.Arrange;
  LPickers := 0;
  for LIndex := 0 to FPanel.ControlCount - 1 do
  begin
    if FPanel.Controls[LIndex] is TDateField then
      Inc(LPickers);
  end;
  Assert.AreEqual(1, LPickers);
  Assert.AreEqual('', FPanel.Value('Day'));
  FPanel.SetDate('Day', '2027-01-07');
  Assert.AreEqual('2027-01-07', FPanel.Value('Day'));
  LBody := TJSONObject.Create;
  try
    FPanel.WriteTo(LBody);
    Assert.AreEqual('2027-01-07', LBody.GetValue('Day').Value);
  finally
    LBody.Free;
  end;
  FPanel.SetDate('Day', '');
  Assert.AreEqual('', FPanel.Value('Day'));
  LBody := TJSONObject.Create;
  try
    FPanel.WriteTo(LBody);
    Assert.IsTrue(LBody.GetValue('Day') is TJSONNull);
  finally
    LBody.Free;
  end;
end;

// Biçim koda yazılı değildir: bilgisayarın ayarı değişince metin de değişir.
procedure TFieldPanelTests.DateText_FollowsSystemFormat;
var
  LOld: TFormatSettings;
begin
  LOld := FormatSettings;
  try
    FormatSettings.DateSeparator   := '.';
    FormatSettings.ShortDateFormat := 'dd.MM.yyyy';
    Assert.AreEqual('07.01.2027', TDateText.Show('2027-01-07'));
    Assert.AreEqual('07.01.2027 09:05', TDateText.Show('2027-01-07T09:05'));
    FormatSettings.DateSeparator   := '/';
    FormatSettings.ShortDateFormat := 'M/d/yyyy';
    Assert.AreEqual('1/7/2027', TDateText.Show('2027-01-07'));
    Assert.AreEqual('2027-01-07 x', TDateText.Show('2027-01-07 x'));
    Assert.AreEqual('2027-13-07', TDateText.Show('2027-13-07'));
    Assert.AreEqual('', TDateText.Show(''));
  finally
    FormatSettings := LOld;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TFieldPanelTests);

end.
