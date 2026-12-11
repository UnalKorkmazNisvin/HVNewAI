unit fEventEdit;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.WinXCtrls,
  Vcl.ComCtrls,
  Vcl.Mask,
  RzEdit,
  RzSpnEdt,
  fBaseEdit,
  fEntityEdit;

type
  /// [workspace].[Events] giriş formu: etkinlik / hatırlatma / nöbet kaydı.
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  TfrmEventEdit = class(TfrmEntityEdit)
    lblFieldTitle: TLabel;
    lblFieldEventTypeID: TLabel;
    lblFieldLocation: TLabel;
    lblFieldGeographicID: TLabel;
    lblFieldStartDate: TLabel;
    lblFieldStartTime: TLabel;
    lblFieldEndDate: TLabel;
    lblFieldEndTime: TLabel;
    lblFieldOrganizerID: TLabel;
    lblFieldDepartmentID: TLabel;
    lblFieldReminderMinutes: TLabel;
    lblFieldView: TLabel;
    lblFieldIconID: TLabel;
    lblFieldNotes: TLabel;
    edtTitle: TEdit;
    lkpEventTypeID: TButtonedEdit;
    edtLocation: TEdit;
    lkpGeographicID: TButtonedEdit;
    dtpStartDate: TDateTimePicker;
    edtStartTime: TEdit;
    dtpEndDate: TDateTimePicker;
    edtEndTime: TEdit;
    lkpOrganizerID: TButtonedEdit;
    lkpDepartmentID: TButtonedEdit;
    spnReminderMinutes: TRzSpinEdit;
    spnView: TRzSpinEdit;
    lkpIconID: TButtonedEdit;
    txtNotes: TMemo;
    chkIsAllDay: TCheckBox;
    chkIsPrivate: TCheckBox;
    chkStatus: TCheckBox;
  protected
    function EntityName: string; override;
    procedure ApplyNewDefaults; override;
  end;

implementation

{$R *.dfm}

uses
  uNotificationSettings;

const
  C_ENTITY_NAME = 'events';  // sunucudaki ad (entities uçları)
  C_VIEW_MY_CALENDAR = 1;   // kişisel takvim ekranı
  C_VIEW_REMINDERS   = 3;   // hatırlatmalar ekranı
  C_VIEW_DUTY_ROSTER = 4;   // nöbet ekranı
  C_REMINDER_NONE    = -1;  // ReminderMinutes: hatırlatma yok

function TfrmEventEdit.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;

// Yeni kayıt, açıldığı ekrana göre başlar: My Calendar ve Reminders ekranından açılan kayıt kişiseldir.
// Başlangıç tarihi verilmediyse (takvimden açılan kayıt günü verir) bugündür (zorunlu alan). Nöbet kaydı gün
// bazındadır: "All day" işaretli açılır (kullanıcı kararı 04.12.2026). Hatırlatma kullanıcının ayarındaki
// süredir (Notification Settings, varsayılan 5 dakika); nöbet kaydında kapalıdır (-1), gece yarısı başlayan
// kayıt için önceki gece hatırlatma gelmesin (kullanıcı kararı 05.12.2026).
procedure TfrmEventEdit.ApplyNewDefaults;
var
  LView: Integer;
begin
  inherited;
  LView := Round(spnView.Value);
  chkIsPrivate.Checked := (LView = C_VIEW_MY_CALENDAR) or (LView = C_VIEW_REMINDERS);
  chkIsAllDay.Checked  := LView = C_VIEW_DUTY_ROSTER;
  if LView = C_VIEW_DUTY_ROSTER then
    spnReminderMinutes.Value := C_REMINDER_NONE
  else
    spnReminderMinutes.Value := TNotificationSettings.DefaultReminderMinutes;
  if not dtpStartDate.Checked then
  begin
    dtpStartDate.Date    := Date;
    dtpStartDate.Checked := True;
  end;
end;

end.
