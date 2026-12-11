unit TestAiKnowledge;

interface

uses
  DUnitX.TestFramework;

type
  /// uAiKnowledge: bilgi tabanı klasörünün okunması (geçici klasörde).
  [TestFixture]
  TAiKnowledgeTests = class
  strict private
    FFolder: string;
    procedure WriteFile(const AName: string; const AText: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MissingFolder_IsEmpty;
    [Test]
    procedure EmptyFolder_IsEmpty;
    [Test]
    procedure ReadsMarkdownAndText_InNameOrder;
    [Test]
    procedure TooLarge_Raises;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  uAiKnowledge;

procedure TAiKnowledgeTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'HVTests-AiKnowledge-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
end;

procedure TAiKnowledgeTests.TearDown;
begin
  if TDirectory.Exists(FFolder) then
    TDirectory.Delete(FFolder, True);
end;

procedure TAiKnowledgeTests.WriteFile(const AName: string; const AText: string);
begin
  TFile.WriteAllText(TPath.Combine(FFolder, AName), AText, TEncoding.UTF8);
end;

procedure TAiKnowledgeTests.MissingFolder_IsEmpty;
var
  LCount: Integer;
begin
  Assert.AreEqual<string>('', TAiKnowledge.ReadFolder(TPath.Combine(FFolder, 'none'), 1000, LCount));
  Assert.AreEqual<Integer>(0, LCount);
  Assert.AreEqual<string>('', TAiKnowledge.ReadFolder('', 1000, LCount));
end;

procedure TAiKnowledgeTests.EmptyFolder_IsEmpty;
var
  LCount: Integer;
begin
  WriteFile('ignored.docx', 'binary');
  Assert.AreEqual<string>('', TAiKnowledge.ReadFolder(FFolder, 1000, LCount));
  Assert.AreEqual<Integer>(0, LCount);
end;

procedure TAiKnowledgeTests.ReadsMarkdownAndText_InNameOrder;
var
  LCount: Integer;
  LText: string;
begin
  WriteFile('20_second.txt', 'Second');
  WriteFile('10_first.md', 'Otel tanımı');
  WriteFile('ignored.json', '{}');
  LText := TAiKnowledge.ReadFolder(FFolder, 1000, LCount);
  Assert.AreEqual<Integer>(2, LCount);
  Assert.IsTrue(LText.StartsWith('<documents>'), LText);
  Assert.IsTrue(LText.EndsWith('</documents>'), LText);
  Assert.IsTrue(LText.Contains('<document name="10_first.md">'), LText);
  Assert.IsTrue(LText.Contains('Otel tanımı'), LText);
  Assert.IsTrue(LText.IndexOf('10_first.md') < LText.IndexOf('20_second.txt'), 'files must be in name order');
  Assert.IsFalse(LText.Contains('ignored'), LText);
end;

procedure TAiKnowledgeTests.TooLarge_Raises;
var
  LCount: Integer;
begin
  WriteFile('big.md', StringOfChar('x', 2000));
  Assert.WillRaise(
    procedure
    begin
      TAiKnowledge.ReadFolder(FFolder, 1000, LCount);
    end, EAiKnowledge);
end;

initialization
  TDUnitX.RegisterTestFixture(TAiKnowledgeTests);

end.
