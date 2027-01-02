unit uFormRequest;

interface

uses
  System.SysUtils,
  System.Classes;

type
  /// Formun arka plan isteği: AWork ana thread dışında çalışır, sonucu (metin, hata) ana thread'de ADone'a verilir.
  /// Form yanıt beklenirken serbest kaldıysa ADone çağrılmaz (TLiveForms).
  ///   TFormRequest.Run(Self, function: string begin Result := LClient.EntityList(...); end,
  ///     procedure(AJson: string; AError: string) begin LSelf.Loaded(AJson, AError); end);
  TFormRequest = class
  public
    class procedure Run(AForm: TComponent; const AWork: TFunc<string>; const ADone: TProc<string, string>); static;
  end;

implementation

uses
  System.Threading,
  uLiveForms;

class procedure TFormRequest.Run(AForm: TComponent; const AWork: TFunc<string>; const ADone: TProc<string, string>);
var
  LDone: TProc<string, string>;
  LTicket: Integer;
  LWork: TFunc<string>;
begin
  LDone   := ADone;
  LTicket := TLiveForms.Ticket(AForm);
  LWork   := AWork;
  TTask.Run(
    procedure
    var
      LError: string;
      LResult: string;
    begin
      LError  := '';
      LResult := '';
      try
        LResult := LWork();
      except
        on E: Exception do
          LError := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          if TLiveForms.IsLive(LTicket) then
            LDone(LResult, LError);
        end);
    end);
end;

end.
