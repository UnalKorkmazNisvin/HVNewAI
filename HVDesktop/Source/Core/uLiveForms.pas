unit uLiveForms;

interface

uses
  System.Classes,
  System.Generics.Collections;

type
  /// Arka plandaki isteğin sonucu ana thread'e döndüğünde form hâlâ duruyor mu? İstekten önce ana thread'de numara
  /// alınır, sonuç uygulanmadan önce sorulur; form serbest kaldıysa sonuç atılır:
  ///   LTicket := TLiveForms.Ticket(Self);
  ///   TTask.Run(... TThread.Queue(nil, procedure begin if TLiveForms.IsLive(LTicket) then ListLoaded(LJson); end)
  /// Form işaretçisi yerine numara kullanılır: serbest kalan formun adresine başka bir form gelebilir. Formun kendisi
  /// bir şey yapmaz; kaydı serbest kalırken silinir. Yalnızca ana thread'den çağrılır.
  TLiveForms = class(TComponent)
  strict private
    class var FInstance: TLiveForms;
    class var FLast: Integer;
    class var FTickets: TDictionary<TComponent, Integer>;
    class constructor CreateTickets;
    class destructor DestroyTickets;
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    class function Ticket(AForm: TComponent): Integer; static;
    class function IsLive(ATicket: Integer): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

class constructor TLiveForms.CreateTickets;
begin
  FTickets  := TDictionary<TComponent, Integer>.Create;
  FInstance := TLiveForms.Create(nil);
end;

class destructor TLiveForms.DestroyTickets;
begin
  FreeAndNil(FInstance);
  FreeAndNil(FTickets);
end;

procedure TLiveForms.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;
  if (AOperation = opRemove) and (FTickets <> nil) then
    FTickets.Remove(AComponent);
end;

class function TLiveForms.Ticket(AForm: TComponent): Integer;
begin
  if not FTickets.TryGetValue(AForm, Result) then
  begin
    Inc(FLast);
    Result := FLast;
    FTickets.Add(AForm, Result);
    AForm.FreeNotification(FInstance);
  end;
end;

class function TLiveForms.IsLive(ATicket: Integer): Boolean;
begin
  Result := (FTickets <> nil) and FTickets.ContainsValue(ATicket);
end;

end.
