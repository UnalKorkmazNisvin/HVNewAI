unit CaptionServiceImp;

interface

uses
  System.Classes,
  System.SysUtils,
  XData.Server.Module,
  XData.Service.Common,
  CaptionService,
  uCaptionRepository;

type
  [ServiceImplementation]
  TCaptionService = class(TInterfacedObject, ICaptionService)
  strict private
    function CurrentUsersID: Integer;
    function NormalizeLanguage(const ALanguage: string): string;
    function ToUpdate(ARequest: TCaptionUpdateRequest): TCaptionUpdate;
    procedure ValidateTexts(ARequest: TCaptionUpdateRequest);
    procedure ValidateUpdate(ARequest: TCaptionUpdateRequest);
  public
    function GetCaptions(Language: string; Version: string): TStream;
    function GetCaption(CaptionID: Integer; Language: string): TCaptionUpdateRequest;
    procedure UpdateCaption(ARequest: TCaptionUpdateRequest);
    function CreateCaption(ARequest: TCaptionUpdateRequest): Integer;
    procedure DeleteCaption(ARequest: TCaptionUpdateRequest);
  end;

implementation

uses
  System.Generics.Collections,
  System.JSON,
  FireDAC.Comp.Client,
  Sparkle.Security,
  XData.Sys.Exceptions,
  uApiLog,
  uApiDatabase,
  uApiRequestInfo;

const
  C_HTTP_BAD_REQUEST = 400;
  C_RESPONSE_FORMAT  = 2;
  C_HTTP_NOT_FOUND   = 404;
  C_MAX_ICON_ID      = 32767;  // IconID smallint
  C_MAX_LEVEL        = 255;    // Level tinyint
  C_MAX_HINT_LENGTH  = 4000;
  C_MAX_SMALLINT     = 32767;  // Group, Line, Order smallint
  C_MAX_TINYINT      = 255;    // Category, Status tinyint
  C_MAX_GROUP_CODE   = 20;
  C_MAX_LABEL_SETS   = 400;   // [system].[Captions].[LabelSets]

function TCaptionService.NormalizeLanguage(const ALanguage: string): string;
var
  LChar: Char;
begin
  Result := UpperCase(Trim(ALanguage));
  if (Length(Result) < 2) or (Length(Result) > 3) then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Language must be a 2 or 3 letter code');
  for LChar in Result do
  begin
    if not CharInSet(LChar, ['A' .. 'Z']) then
      raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Language must be a 2 or 3 letter code');
  end;
end;

function TCaptionService.GetCaptions(Language: string; Version: string): TStream;
var
  LConnection: TFDConnection;
  LCurrentVersion: string;
  LJson: TJSONObject;
  LLanguage: string;
  LRepository: TCaptionRepository;
begin
  LLanguage := NormalizeLanguage(Language);
  LJson     := TJSONObject.Create;
  try
    LConnection := TApiDatabase.NewConnection;
    try
      LRepository := TCaptionRepository.Create(LConnection);
      try
        LCurrentVersion := LRepository.CurrentVersion;
        LJson.AddPair('language', LLanguage);
        LJson.AddPair('version', LCurrentVersion);
        LJson.AddPair('format', TJSONNumber.Create(C_RESPONSE_FORMAT));
        // İstemcinin elindeki sürüm güncelse tablo okunmaz ve içerik gönderilmez.
        if (Version <> '') and (Version = LCurrentVersion) then
          LJson.AddPair('unchanged', TJSONBool.Create(True))
        else
          LRepository.FillCaptions(LLanguage, LJson);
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
  TXDataOperationContext.Current.Response.Headers.SetValue('content-type', 'application/json; charset=utf-8');
end;

function TCaptionService.CurrentUsersID: Integer;
var
  LClaim: TUserClaim;
  LUser: IUserIdentity;
begin
  Result := 0;
  LUser  := TXDataOperationContext.Current.Request.User;
  if LUser <> nil then
  begin
    LClaim := LUser.Claims.Find('sub');
    if LClaim <> nil then
      Result := StrToIntDef(LClaim.AsString, 0);
  end;
  if Result <= 0 then
    raise EXDataHttpUnauthorized.Create('The session is invalid; please sign in again');
end;

procedure CheckRange(const AName: string; AValue: Integer; AMax: Integer);
begin
  if (AValue < 0) or (AValue > AMax) then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, Format('%s must be between 0 and %d', [AName, AMax]));
end;

procedure TCaptionService.ValidateTexts(ARequest: TCaptionUpdateRequest);
begin
  if ARequest = nil then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Request body is empty');
  if Trim(ARequest.NameEN) = '' then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'The English name is required');
  if (ARequest.IconID < 0) or (ARequest.IconID > C_MAX_ICON_ID) then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'IconID is out of range');
  if (ARequest.Level < 0) or (ARequest.Level > C_MAX_LEVEL) then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Level must be between 0 and 255');
  if (Length(ARequest.HintEN) > C_MAX_HINT_LENGTH) or (Length(ARequest.HintTR) > C_MAX_HINT_LENGTH) or
    (Length(ARequest.HintUser) > C_MAX_HINT_LENGTH) then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Hint text is too long');
  CheckRange('Group', ARequest.Group, C_MAX_SMALLINT);
  CheckRange('Lines', ARequest.Lines, C_MAX_SMALLINT);
  CheckRange('Order', ARequest.Order, C_MAX_SMALLINT);
  CheckRange('TruvaID', ARequest.TruvaID, MaxInt);
  CheckRange('ReferenceID', ARequest.ReferenceID, MaxInt);
  if Length(ARequest.LabelSets) > C_MAX_LABEL_SETS then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'LabelSets can be at most 400 characters');
  CheckRange('Category', ARequest.Category, C_MAX_TINYINT);
  CheckRange('Status', ARequest.Status, C_MAX_TINYINT);
  if Length(ARequest.GroupCode) > C_MAX_GROUP_CODE then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'GroupCode can be at most 20 characters');
end;

procedure TCaptionService.ValidateUpdate(ARequest: TCaptionUpdateRequest);
begin
  ValidateTexts(ARequest);
  if ARequest.CaptionID <= 0 then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'CaptionID is required');
end;

function TCaptionService.ToUpdate(ARequest: TCaptionUpdateRequest): TCaptionUpdate;
begin
  Result              := Default(TCaptionUpdate);
  Result.CaptionID    := ARequest.CaptionID;
  Result.CaptionType  := ARequest.CaptionType;
  Result.Language     := NormalizeLanguage(ARequest.Language);
  Result.NameEN       := Trim(ARequest.NameEN);
  Result.NameTR       := Trim(ARequest.NameTR);
  Result.HintTR       := Trim(ARequest.HintTR);
  Result.NameUser     := Trim(ARequest.NameUser);
  Result.HintEN       := Trim(ARequest.HintEN);
  Result.HintUser     := Trim(ARequest.HintUser);
  Result.IconID       := ARequest.IconID;
  Result.Level        := ARequest.Level;
  Result.Group        := ARequest.Group;
  Result.Lines        := ARequest.Lines;
  Result.Order        := ARequest.Order;
  Result.TruvaID      := ARequest.TruvaID;
  Result.ReferenceID  := ARequest.ReferenceID;
  Result.LabelSets    := Trim(ARequest.LabelSets);
  Result.NamesJson    := Trim(ARequest.NamesJson);
  Result.HintsJson    := Trim(ARequest.HintsJson);
  Result.GroupCode    := Trim(ARequest.GroupCode);
  Result.Category     := ARequest.Category;
  Result.Status       := ARequest.Status;
  Result.IsGroup      := ARequest.IsGroup;
  Result.IsDefault    := ARequest.IsDefault;
  Result.IsSpecial    := ARequest.IsSpecial;
  // Kullanıcı ve terminal istek gövdesinden değil oturumdan alınır: SaveCaption yetkiyi bu UserID ile
  // denetler, gövdedeki değere güvenilirse başka bir kullanıcının yetkisiyle yazılabilirdi.
  Result.UserID       := CurrentUsersID;
  Result.UserTerminal := TApiRequestInfo.ClientTerminal;
end;

function TCaptionService.GetCaption(CaptionID: Integer; Language: string): TCaptionUpdateRequest;
var
  LCaption: TCaptionUpdate;
  LConnection: TFDConnection;
  LFound: Boolean;
  LRepository: TCaptionRepository;
begin
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TCaptionRepository.Create(LConnection);
    try
      LFound := LRepository.GetCaption(CaptionID, NormalizeLanguage(Language), LCaption);
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
  if not LFound then
    raise EXDataHttpException.Create(C_HTTP_NOT_FOUND, 'Caption not found');
  // Dönen nesneyi XData serbest bırakır.
  Result             := TCaptionUpdateRequest.Create;
  Result.CaptionID   := LCaption.CaptionID;
  Result.CaptionType := LCaption.CaptionType;
  Result.CaptionCode := LCaption.CaptionCode;
  Result.Language    := LCaption.Language;
  Result.NameEN      := LCaption.NameEN;
  Result.NameTR      := LCaption.NameTR;
  Result.HintTR      := LCaption.HintTR;
  Result.NameUser    := LCaption.NameUser;
  Result.HintEN      := LCaption.HintEN;
  Result.HintUser    := LCaption.HintUser;
  Result.IconID      := LCaption.IconID;
  Result.Level       := LCaption.Level;
  Result.Group       := LCaption.Group;
  Result.Lines       := LCaption.Lines;
  Result.Order       := LCaption.Order;
  Result.TruvaID     := LCaption.TruvaID;
  Result.ReferenceID := LCaption.ReferenceID;
  Result.LabelSets   := LCaption.LabelSets;
  Result.NamesJson   := LCaption.NamesJson;
  Result.HintsJson   := LCaption.HintsJson;
  Result.GroupCode   := LCaption.GroupCode;
  Result.Category    := LCaption.Category;
  Result.Status      := LCaption.Status;
  Result.IsGroup     := LCaption.IsGroup;
  Result.IsDefault   := LCaption.IsDefault;
  Result.IsSpecial   := LCaption.IsSpecial;
end;

procedure TCaptionService.UpdateCaption(ARequest: TCaptionUpdateRequest);
var
  LConnection: TFDConnection;
  LRepository: TCaptionRepository;
  LUpdate: TCaptionUpdate;
begin
  ValidateUpdate(ARequest);
  LUpdate     := ToUpdate(ARequest);
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TCaptionRepository.Create(LConnection);
    try
      LRepository.UpdateCaption(LUpdate);
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
  TApiLog.Info(Format('Caption updated. CaptionID=%d Language=%s UsersID=%d',
    [LUpdate.CaptionID, LUpdate.Language, LUpdate.UserID]));
end;

function TCaptionService.CreateCaption(ARequest: TCaptionUpdateRequest): Integer;
var
  LConnection: TFDConnection;
  LRepository: TCaptionRepository;
  LUpdate: TCaptionUpdate;
begin
  ValidateTexts(ARequest);
  if (ARequest.CaptionType <> C_CAPTION_TYPE_LABEL) and (ARequest.CaptionType <> C_CAPTION_TYPE_MESSAGE) then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'CaptionType must be 1003 or 1005');
  LUpdate     := ToUpdate(ARequest);
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TCaptionRepository.Create(LConnection);
    try
      Result := LRepository.CreateCaption(LUpdate);
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
  TApiLog.Info(Format('Caption created. CaptionID=%d CaptionType=%d UsersID=%d',
    [Result, LUpdate.CaptionType, LUpdate.UserID]));
end;

procedure TCaptionService.DeleteCaption(ARequest: TCaptionUpdateRequest);
var
  LConnection: TFDConnection;
  LRepository: TCaptionRepository;
  LUpdate: TCaptionUpdate;
begin
  if (ARequest = nil) or (ARequest.CaptionID <= 0) then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'CaptionID is required');
  LUpdate              := Default(TCaptionUpdate);
  LUpdate.CaptionID    := ARequest.CaptionID;
  LUpdate.UserID       := CurrentUsersID;
  LUpdate.UserTerminal := TApiRequestInfo.ClientTerminal;
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TCaptionRepository.Create(LConnection);
    try
      LRepository.DeleteCaption(LUpdate);
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
  TApiLog.Info(Format('Caption deleted. CaptionID=%d UsersID=%d', [LUpdate.CaptionID, LUpdate.UserID]));
end;

initialization
  RegisterServiceType(TCaptionService);

end.
