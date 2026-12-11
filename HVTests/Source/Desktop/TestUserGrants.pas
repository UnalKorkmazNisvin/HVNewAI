unit TestUserGrants;

interface

uses
  DUnitX.TestFramework;

type
  /// uUserGrants (istemci): GET grants yanıtının yüklenmesi ve kümülatif yetki seviyeleri.
  /// Kural: küçük numara daha yetkilidir (10439 Admin ... 10444 Read); raporda 10445 < 10446 < 10447.
  [TestFixture]
  TUserGrantsTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UpdateLevel_AllowsReadCreateUpdate_NotDelete;
    [Test]
    procedure AdminLevel_AllowsEverything;
    [Test]
    procedure ReadLevel_OnlyRead;
    [Test]
    procedure UnknownForm_HasNoRights;
    [Test]
    procedure SuperUserRow_AppliesToEveryForm;
    [Test]
    procedure OwnRow_WinsOverSuperUserRow;
    [Test]
    procedure ReportLevels_FromReportsColumn;
    [Test]
    procedure ReportRow_GivesNoFormRights;
    [Test]
    procedure ShortRows_AreIgnored;
    [Test]
    procedure InvalidResponse_Raises;
    [Test]
    procedure Reload_ReplacesPreviousGrants;
  end;

implementation

uses
  System.SysUtils,
  uUserGrants;

const
  C_FORM_HOTELS = 10183;
  C_FORM_ROOMS  = 10184;

function Row(AFormID: Integer; ALevel: Integer; AReportLevel: Integer = 0): string;
begin
  Result := Format('[%d,1013,1,2,%d,0,%d]', [AFormID, ALevel, AReportLevel]);
end;

procedure LoadRows(const ARows: array of string);
begin
  TUserGrants.LoadFromJson('{"items":[' + string.Join(',', ARows) + ']}');
end;

procedure TUserGrantsTests.Setup;
begin
  TUserGrants.Clear;
end;

procedure TUserGrantsTests.TearDown;
begin
  TUserGrants.Clear;
end;

procedure TUserGrantsTests.UpdateLevel_AllowsReadCreateUpdate_NotDelete;
begin
  LoadRows([Row(C_FORM_HOTELS, C_GRANT_UPDATE)]);
  Assert.IsTrue(TUserGrants.CanOpen(C_FORM_HOTELS));
  Assert.IsTrue(TUserGrants.Can(C_FORM_HOTELS, gaCreate));
  Assert.IsTrue(TUserGrants.Can(C_FORM_HOTELS, gaUpdate));
  Assert.IsFalse(TUserGrants.Can(C_FORM_HOTELS, gaDelete));
  Assert.IsFalse(TUserGrants.Can(C_FORM_HOTELS, gaSupervise));
  Assert.IsFalse(TUserGrants.Can(C_FORM_HOTELS, gaAdmin));
end;

procedure TUserGrantsTests.AdminLevel_AllowsEverything;
var
  LAction: TGrantAction;
begin
  LoadRows([Row(C_FORM_HOTELS, C_GRANT_ADMIN)]);
  for LAction := Low(TGrantAction) to High(TGrantAction) do
    Assert.IsTrue(TUserGrants.Can(C_FORM_HOTELS, LAction));
end;

procedure TUserGrantsTests.ReadLevel_OnlyRead;
begin
  LoadRows([Row(C_FORM_HOTELS, C_GRANT_READ)]);
  Assert.IsTrue(TUserGrants.Can(C_FORM_HOTELS, gaRead));
  Assert.IsFalse(TUserGrants.Can(C_FORM_HOTELS, gaCreate));
end;

procedure TUserGrantsTests.UnknownForm_HasNoRights;
begin
  LoadRows([Row(C_FORM_HOTELS, C_GRANT_ADMIN)]);
  Assert.IsFalse(TUserGrants.CanOpen(C_FORM_ROOMS));
  Assert.AreEqual<Integer>(0, TUserGrants.Grant(C_FORM_ROOMS).Level);
  Assert.AreEqual<Integer>(C_FORM_ROOMS, TUserGrants.Grant(C_FORM_ROOMS).FormID);
end;

procedure TUserGrantsTests.SuperUserRow_AppliesToEveryForm;
begin
  LoadRows([Row(C_ALL_FORMS, C_GRANT_ADMIN)]);
  Assert.IsTrue(TUserGrants.Can(C_FORM_HOTELS, gaDelete));
  Assert.IsTrue(TUserGrants.Can(C_FORM_ROOMS, gaAdmin));
  Assert.AreEqual<Integer>(C_FORM_ROOMS, TUserGrants.Grant(C_FORM_ROOMS).FormID);
end;

procedure TUserGrantsTests.OwnRow_WinsOverSuperUserRow;
begin
  LoadRows([Row(C_ALL_FORMS, C_GRANT_ADMIN), Row(C_FORM_HOTELS, C_GRANT_READ)]);
  Assert.IsFalse(TUserGrants.Can(C_FORM_HOTELS, gaUpdate));
  Assert.IsTrue(TUserGrants.Can(C_FORM_ROOMS, gaUpdate));
end;

procedure TUserGrantsTests.ReportLevels_FromReportsColumn;
begin
  LoadRows([Row(C_FORM_HOTELS, C_GRANT_READ, C_REPORT_EXPORT)]);
  Assert.IsTrue(TUserGrants.Grant(C_FORM_HOTELS).CanPreview);
  Assert.IsTrue(TUserGrants.Grant(C_FORM_HOTELS).CanExport);
  Assert.IsFalse(TUserGrants.Grant(C_FORM_HOTELS).CanSeePersonalData);
end;

procedure TUserGrantsTests.ReportRow_GivesNoFormRights;
begin
  LoadRows([Row(C_FORM_HOTELS, C_REPORT_PERSONAL)]);
  Assert.IsTrue(TUserGrants.Grant(C_FORM_HOTELS).CanSeePersonalData);
  Assert.IsFalse(TUserGrants.CanOpen(C_FORM_HOTELS));
end;

procedure TUserGrantsTests.ShortRows_AreIgnored;
begin
  TUserGrants.LoadFromJson('{"items":[[10183,1013,1,2,10439,0]]}');
  Assert.AreEqual<Integer>(0, TUserGrants.Count);
end;

procedure TUserGrantsTests.InvalidResponse_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      TUserGrants.LoadFromJson('[]');
    end, EArgumentException);
  Assert.WillRaise(
    procedure
    begin
      TUserGrants.LoadFromJson('{"rows":[]}');
    end, EArgumentException);
end;

procedure TUserGrantsTests.Reload_ReplacesPreviousGrants;
begin
  LoadRows([Row(C_FORM_HOTELS, C_GRANT_ADMIN)]);
  LoadRows([Row(C_FORM_ROOMS, C_GRANT_READ)]);
  Assert.IsFalse(TUserGrants.CanOpen(C_FORM_HOTELS));
  Assert.IsTrue(TUserGrants.CanOpen(C_FORM_ROOMS));
  Assert.AreEqual<Integer>(1, TUserGrants.Count);
end;

initialization
  TDUnitX.RegisterTestFixture(TUserGrantsTests);

end.
