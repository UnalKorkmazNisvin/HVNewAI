unit uJsonHelper;

interface

uses
  System.Generics.Collections,
  System.JSON;

type
  /// Sunucu yanıtlarını okumak için küçük yardımcılar. Üye adları büyük/küçük harfe bakılmadan aranır;
  /// üye yoksa ya da null ise, nesnenin kendisi yoksa (nil; ör. boş listede seçili satır) da varsayılan değer döner.
  TJsonHelper = class
  public
    class function Find(AObject: TJSONObject; const AName: string): TJSONValue; static;
    class function Str(AObject: TJSONObject; const AName: string): string; static;
    class function Int(AObject: TJSONObject; const AName: string; ADefault: Integer = 0): Integer; static;
    class function Bool(AObject: TJSONObject; const AName: string): Boolean; static;
    /// Sunucunun UTC kayıt anlarını (CreatedAt, UpdatedAt ...; "2026-12-15T10:30:00Z", Sql\076) bilgisayarın
    /// yerel saatiyle "yyyy-mm-dd hh:nn:ss" olarak verir. Z ekli olmayan metin (yerel tarih-saat, sayı, ad)
    /// olduğu gibi döner.
    class function LocalTimeText(const AValue: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils;

const
  C_UTC_SUFFIX         = 'Z';
  C_ISO_DATE_TIME_LEN  = 20;   // yyyy-mm-ddThh:nn:ssZ
  C_FORMAT_LOCAL_TIME  = 'yyyy-mm-dd hh:nn:ss';

class function TJsonHelper.Find(AObject: TJSONObject; const AName: string): TJSONValue;
var
  LIndex: Integer;
begin
  Result := nil;
  if AObject = nil then
    Exit;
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

class function TJsonHelper.LocalTimeText(const AValue: string): string;
var
  LTime: TDateTime;
begin
  Result := AValue;
  if (Length(AValue) >= C_ISO_DATE_TIME_LEN) and AValue.EndsWith(C_UTC_SUFFIX) and (Pos('T', AValue) = 11) and
    TryISO8601ToDate(AValue, LTime, False) then
    Result := FormatDateTime(C_FORMAT_LOCAL_TIME, LTime);
end;

end.
