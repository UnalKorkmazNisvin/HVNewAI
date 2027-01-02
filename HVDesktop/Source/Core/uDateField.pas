unit uDateField;

interface

uses
  System.Classes,
  Vcl.ComCtrls;

type
  /// Boş bırakılabilen tarih kutusu: takvimden seçilir ya da yazılır, işareti kaldırılınca boştur. Biçimi bilgisayarın
  /// kısa tarihidir. Değeri sunucu biçimindedir (yyyy-mm-dd, boş = ''). Parent'ı verildikten sonra kullanılır.
  TDateField = class(TDateTimePicker)
  strict private
    FIsDropped: Boolean;
    FOnDateChange: TNotifyEvent;
    FShown: string;
    procedure CalendarClosed(Sender: TObject);
    procedure CalendarOpened(Sender: TObject);
    function GetIsoDate: string;
    procedure Notify;
    procedure SetIsoDate(const AValue: string);
  protected
    procedure Change; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// Tarih değilse ya da denetimin gösterebileceğinden eskiyse kutu boşalır. OnDateChange çağrılmaz.
    property IsoDate: string read GetIsoDate write SetIsoDate;
    /// Kullanıcı tarihi değiştirdi; takvim açıkken değil, kapanınca gelir.
    property OnDateChange: TNotifyEvent read FOnDateChange write FOnDateChange;
  end;

const
  C_DATE_FIELD_WIDTH = 124;   // işaret kutusu, tarih ve takvim düğmesi sığar (96 DPI)

implementation

uses
  System.SysUtils;

const
  C_ISO_DATE = 'yyyy-mm-dd';
  C_MIN_YEAR = 1900;   // TfrmEntityEdit ile aynı: daha eski tarih "tarih yok" sayılır

constructor TDateField.Create(AOwner: TComponent);
begin
  inherited;
  ShowCheckbox := True;
  OnDropDown   := CalendarOpened;
  OnCloseUp    := CalendarClosed;
end;

function TDateField.GetIsoDate: string;
begin
  Result := '';
  if Checked then
    Result := FormatDateTime(C_ISO_DATE, Date);
end;

procedure TDateField.SetIsoDate(const AValue: string);
var
  LDate: TDateTime;
  LYear: Integer;
begin
  LYear := StrToIntDef(Copy(AValue, 1, 4), 0);
  if (LYear >= C_MIN_YEAR) and TryEncodeDate(LYear, StrToIntDef(Copy(AValue, 6, 2), 0),
    StrToIntDef(Copy(AValue, 9, 2), 0), LDate) then
  begin
    Date    := LDate;
    Checked := True;
  end
  else
  begin
    // Kutu işaretlenince bugünden başlar.
    Date    := System.SysUtils.Date;
    Checked := False;
  end;
  FShown := IsoDate;
end;

procedure TDateField.Notify;
begin
  if IsoDate = FShown then
    Exit;
  FShown := IsoDate;
  if Assigned(FOnDateChange) then
    FOnDateChange(Self);
end;

// Takvim açıkken VCL işareti henüz koymamıştır; değer takvim kapanınca okunur.
procedure TDateField.Change;
begin
  inherited;
  if not FIsDropped then
    Notify;
end;

procedure TDateField.CalendarOpened(Sender: TObject);
begin
  FIsDropped := True;
end;

procedure TDateField.CalendarClosed(Sender: TObject);
begin
  FIsDropped := False;
  Notify;
end;

end.
