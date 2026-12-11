unit uJsonHelper;

interface

uses
  System.Generics.Collections,
  System.JSON;

type
  /// Sunucu yanıtlarını okumak için küçük yardımcılar. Üye adları büyük/küçük harfe bakılmadan aranır;
  /// üye yoksa ya da null ise varsayılan değer döner.
  TJsonHelper = class
  public
    class function Find(AObject: TJSONObject; const AName: string): TJSONValue; static;
    class function Str(AObject: TJSONObject; const AName: string): string; static;
    class function Int(AObject: TJSONObject; const AName: string; ADefault: Integer = 0): Integer; static;
    class function Bool(AObject: TJSONObject; const AName: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

class function TJsonHelper.Find(AObject: TJSONObject; const AName: string): TJSONValue;
var
  LIndex: Integer;
begin
  Result := nil;
  for LIndex := 0 to AObject.Count - 1 do
  begin
    if (Result = nil) and SameText(AObject.Pairs[LIndex].JsonString.Value, AName) then
      Result := AObject.Pairs[LIndex].JsonValue;
  end;
end;

class function TJsonHelper.Str(AObject: TJSONObject; const AName: string): string;
var
  LValue: TJSONValue;
begin
  LValue := Find(AObject, AName);
  if (LValue = nil) or (LValue is TJSONNull) then
    Exit('');
  Result := LValue.Value;
end;

class function TJsonHelper.Int(AObject: TJSONObject; const AName: string; ADefault: Integer): Integer;
begin
  Result := StrToIntDef(Str(AObject, AName), ADefault);
end;

class function TJsonHelper.Bool(AObject: TJSONObject; const AName: string): Boolean;
begin
  Result := SameText(Str(AObject, AName), 'true');
end;

end.
