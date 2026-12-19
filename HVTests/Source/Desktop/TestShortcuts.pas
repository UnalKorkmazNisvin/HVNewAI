unit TestShortcuts;

interface

uses
  DUnitX.TestFramework;

type
  /// İ8: ortak kısayol tablosu (uShortcuts.TShortcuts.CommandOf). Tablo değişirse kılavuz da güncellenmeli.
  [TestFixture]
  TShortcutsTests = class
  public
    [Test]
    procedure CommandOf_MapsCommonSet;
    [Test]
    procedure CommandOf_IgnoresOtherModifiers;
  end;

implementation

uses
  System.Classes,
  Winapi.Windows,
  uShortcuts;

procedure TShortcutsTests.CommandOf_MapsCommonSet;
begin
  Assert.IsTrue(TShortcuts.CommandOf(Ord('N'), [ssCtrl]) = scNew, 'Ctrl+N');
  Assert.IsTrue(TShortcuts.CommandOf(Ord('S'), [ssCtrl]) = scSave, 'Ctrl+S');
  Assert.IsTrue(TShortcuts.CommandOf(Ord('F'), [ssCtrl]) = scSearch, 'Ctrl+F');
  Assert.IsTrue(TShortcuts.CommandOf(VK_F5, []) = scRefresh, 'F5');
  Assert.IsTrue(TShortcuts.CommandOf(Ord('K'), [ssCtrl]) = scPalette, 'Ctrl+K');
end;

procedure TShortcutsTests.CommandOf_IgnoresOtherModifiers;
begin
  // Ctrl+Shift+S, Alt+N, düz N ve Ctrl+F5 kısayol değildir (metin kutularında ve diğer işlerde serbest kalır).
  Assert.IsTrue(TShortcuts.CommandOf(Ord('S'), [ssCtrl, ssShift]) = scNone, 'Ctrl+Shift+S');
  Assert.IsTrue(TShortcuts.CommandOf(Ord('N'), [ssAlt]) = scNone, 'Alt+N');
  Assert.IsTrue(TShortcuts.CommandOf(Ord('N'), []) = scNone, 'N');
  Assert.IsTrue(TShortcuts.CommandOf(VK_F5, [ssCtrl]) = scNone, 'Ctrl+F5');
  Assert.IsTrue(TShortcuts.CommandOf(VK_ESCAPE, []) = scNone, 'Esc');
end;

initialization
  TDUnitX.RegisterTestFixture(TShortcutsTests);

end.
