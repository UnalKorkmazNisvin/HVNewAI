unit GrantServiceImp;

interface

uses
  System.Classes,
  System.SysUtils,
  XData.Server.Module,
  XData.Service.Common,
  GrantService;

type
  [ServiceImplementation]
  TGrantService = class(TInterfacedObject, IGrantService)
  public
    function GetGrants: TStream;
    function GetForms(Language: string): TStream;
  end;

implementation

uses
  System.Generics.Collections,
  System.JSON,
  FireDAC.Comp.Client,
  uApiDatabase,
  uApiRequestInfo,
  uGrantRepository;

const
  C_RESPONSE_FORMAT = 1;
  C_BASE_LANGUAGE   = 'EN';
  C_CONTENT_TYPE    = 'application/json; charset=utf-8';

// Dil kodu 2 ya da 3 harf değilse İngilizce kabul edilir.
function NormalizeLanguage(const ALanguage: string): string;
var
  LChar: Char;
  LValid: Boolean;
begin
  Result := UpperCase(Trim(ALanguage));
  LValid := (Length(Result) >= 2) and (Length(Result) <= 3);
  for LChar in Result do
    LValid := LValid and CharInSet(LChar, ['A'..'Z']);
  if not LValid then
    Result := C_BASE_LANGUAGE;
end;

function TGrantService.GetForms(Language: string): TStream;
var
  LConnection: TFDConnection;
  LJson: TJSONObject;
  LLanguage: string;
  LRepository: TGrantRepository;
begin
  LLanguage := NormalizeLanguage(Language);
  LJson     := TJSONObject.Create;
  try
    LJson.AddPair('language', LLanguage);
    LConnection := TApiDatabase.NewConnection;
    try
      LRepository := TGrantRepository.Create(LConnection);
      try
        LRepository.FillForms(LLanguage, LJson);
      finally
        LRepository.Free;
      end;
    finally
      LConnection.Free;
    end;
    Result          := TStringStream.Create(LJson.ToJSON, TEncoding.UTF8);
    Result.Position := 0;
  finally
    LJson.Free;
  end;
  TXDataOperationContext.Current.Response.Headers.SetValue('content-type', C_CONTENT_TYPE);
end;

function TGrantService.GetGrants: TStream;
var
  LConnection: TFDConnection;
  LJson: TJSONObject;
  LRepository: TGrantRepository;
  LUsersID: Integer;
begin
  LUsersID := TApiRequestInfo.UsersID;
  LJson    := TJSONObject.Create;
  try
    LJson.AddPair('format', TJSONNumber.Create(C_RESPONSE_FORMAT));
    LConnection := TApiDatabase.NewConnection;
    try
      LRepository := TGrantRepository.Create(LConnection);
      try
        LRepository.FillGrants(LUsersID, LJson);
      finally
        LRepository.Free;
      end;
    finally
      LConnection.Free;
    end;
    // Akış olduğu gibi yanıt gövdesi olur; XData akışı kendisi serbest bırakır.
    Result          := TStringStream.Create(LJson.ToJSON, TEncoding.UTF8);
    Result.Position := 0;
  finally
    LJson.Free;
  end;
  TXDataOperationContext.Current.Response.Headers.SetValue('content-type', C_CONTENT_TYPE);
end;

initialization
  RegisterServiceType(TGrantService);

end.
