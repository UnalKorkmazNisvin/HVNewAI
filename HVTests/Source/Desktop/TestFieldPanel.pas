unit TestFieldPanel;

interface

uses
  Vcl.Controls,
  Vcl.Forms,
  DUnitX.TestFramework,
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
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Vcl.ExtCtrls;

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

initialization
  TDUnitX.RegisterTestFixture(TFieldPanelTests);

end.
