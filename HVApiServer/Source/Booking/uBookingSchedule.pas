unit uBookingSchedule;

interface

uses
  System.Generics.Collections;

type
  /// Rezervasyon görevlerinin zaman ve log kuralları (uBookingJobs). Veritabanına erişmez.
  TBookingSchedule = class
  strict private
    /// Görev -> yazılmış son hata
    FErrors: TDictionary<string, string>;
  public
    constructor Create;
    destructor Destroy; override;
    /// Gece denetimi günde bir kez, 03:00-06:00 arasında başlar. ALastDay: son denetimin günü (0: hiç).
    class function IsAuditDue(ANow: TDateTime; ALastDay: TDate): Boolean; static;
    /// Görev hata verdi: aynı görevin aynı hatası art arda gelirse yalnızca ilki yazılır (True).
    function IsNewError(const AJob: string; const AError: string): Boolean;
    /// Görev çalıştı: önceki turda hatalıysa True (bir kez "yeniden çalışıyor" yazılır).
    function IsRecovered(const AJob: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils;

const
  C_AUDIT_FROM_HOUR = 3;
  C_AUDIT_TO_HOUR   = 6;

constructor TBookingSchedule.Create;
begin
  inherited Create;
  FErrors := TDictionary<string, string>.Create;
end;

destructor TBookingSchedule.Destroy;
begin
  FErrors.Free;
  inherited;
end;

class function TBookingSchedule.IsAuditDue(ANow: TDateTime; ALastDay: TDate): Boolean;
begin
  Result := (HourOf(ANow) >= C_AUDIT_FROM_HOUR) and (HourOf(ANow) < C_AUDIT_TO_HOUR)
    and (DateOf(ANow) <> DateOf(ALastDay));
end;

function TBookingSchedule.IsNewError(const AJob: string; const AError: string): Boolean;
var
  LLast: string;
begin
  Result := not FErrors.TryGetValue(AJob, LLast) or (LLast <> AError);
  if Result then
    FErrors.AddOrSetValue(AJob, AError);
end;

function TBookingSchedule.IsRecovered(const AJob: string): Boolean;
begin
  Result := FErrors.ContainsKey(AJob);
  if Result then
    FErrors.Remove(AJob);
end;

end.
