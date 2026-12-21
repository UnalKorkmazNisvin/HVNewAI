unit EntityV1ServiceImp;

interface

uses
  System.Classes,
  System.SysUtils,
  System.JSON,
  XData.Server.Module,
  XData.Service.Common,
  EntityService,
  EntityV1Service,
  uEntityRepository;

type
  /// v1 uçları iş kuralını yeniden yazmaz: istekten TEntityRequest kurar ve TEntityService'e devreder
  /// (parola hash'i, anlık olaylar, bildirim tetikleme, log tek yerde kalır).
  [ServiceImplementation]
  TEntityV1Service = class(TInterfacedObject, IEntityV1Service)
  strict private
    function ReadBody(ABody: TStream): string;
    function NewRequest(const AName: string; AId: Integer; const AData: string): TEntityRequest;
    function ToStream(const AText: string): TStream;
  public
    function GetEntities: TStream;
    function GetEntityMetadata(Name: string): TStream;
    function GetScreens: TStream;
    function ListItems(Name: string; Body: TStream): TStream;
    function GetItem(Name: string; Id: Integer; Language: string): TStream;
    function CreateItem(Name: string; Body: TStream): Integer;
    function UpdateItem(Name: string; Id: Integer; Body: TStream): Integer;
    procedure DeleteItem(Name: string; Id: Integer);
    function GetHistory(Name: string; Id: Integer; Language: string): TStream;
  end;

implementation

uses
  FireDAC.Comp.Client,
  XData.Sys.Exceptions,
  EntityServiceImp,
  uApiDatabase,
  uApiRequestInfo,
  uScreenDefsRepository;

const
  C_HTTP_BAD_REQUEST = 400;
  C_HTTP_NOT_FOUND   = 404;
  C_READ_CHUNK       = 8192;
  C_CONTENT_TYPE     = 'application/json; charset=utf-8';
  C_FIELD_LANGUAGE   = 'Language';

// Gövdeyi UTF-8 metin olarak okur (BOM atlanır). Akış XData'nındır; serbest bırakılmaz.
function TEntityV1Service.ReadBody(ABody: TStream): string;
var
  LBuffer: TBytesStream;
  LChunk: TBytes;
  LRead: Integer;
begin
  Result := '';
  if ABody = nil then
    Exit;
  LBuffer := TBytesStream.Create;
  try
    SetLength(LChunk, C_READ_CHUNK);
    repeat
      LRead := ABody.Read(LChunk[0], Length(LChunk));
      if LRead > 0 then
        LBuffer.WriteBuffer(LChunk[0], LRead);
    until LRead <= 0;
    Result := TEncoding.UTF8.GetString(LBuffer.Bytes, 0, LBuffer.Size);
  finally
    LBuffer.Free;
  end;
  if (Result <> '') and (Result[1] = #$FEFF) then
    Delete(Result, 1, 1);
end;

function TEntityV1Service.NewRequest(const AName: string; AId: Integer; const AData: string): TEntityRequest;
begin
  Result        := TEntityRequest.Create;
  Result.Entity := AName;
  Result.Id     := AId;
  Result.Data   := AData;
end;

// Akış olduğu gibi yanıt gövdesi olur; XData akışı kendisi serbest bırakır.
function TEntityV1Service.ToStream(const AText: string): TStream;
begin
  Result          := TStringStream.Create(AText, TEncoding.UTF8);
  Result.Position := 0;
  TXDataOperationContext.Current.Response.Headers.SetValue('content-type', C_CONTENT_TYPE);
end;

function TEntityV1Service.GetEntities: TStream;
var
  LArray: TJSONArray;
  LInfo: TEntityInfo;
  LItem: TJSONObject;
  LJson: TJSONObject;
begin
  LJson := TJSONObject.Create;
  try
    LArray := TJSONArray.Create;
    LJson.AddPair('entities', LArray);
    for LInfo in TEntityRepository.AllEntities do
    begin
      LItem := TJSONObject.Create;
      LArray.AddElement(LItem);
      LItem.AddPair('name', LInfo.Name);
      LItem.AddPair('schema', LInfo.Schema);
      LItem.AddPair('key', LInfo.KeyParam);
      LItem.AddPair('list', TJSONBool.Create(LInfo.ListProc <> ''));
      LItem.AddPair('item', TJSONBool.Create(LInfo.ItemProc <> ''));
      LItem.AddPair('save', TJSONBool.Create(LInfo.CrudProc <> ''));
      LItem.AddPair('delete', TJSONBool.Create(LInfo.CrudProc <> ''));
    end;
    Result := ToStream(LJson.ToJSON);
  finally
    LJson.Free;
  end;
end;

// Parametre ve kolon bilgisi SQL Server kataloğundan okunur ([system].[GetProcedureMetadata]);
// yordam değişince yanıt kendiliğinden güncellenir.
function TEntityV1Service.GetEntityMetadata(Name: string): TStream;
var
  LConnection: TFDConnection;
  LInfo: TEntityInfo;
  LRepository: TEntityRepository;
  LText: string;
begin
  if not TEntityRepository.TryFind(Name, LInfo) then
    raise EXDataHttpException.Create(C_HTTP_NOT_FOUND, 'Unknown entity');
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TEntityRepository.Create(LConnection);
    try
      LText := LRepository.MetadataJson(LInfo, TApiRequestInfo.UsersID);
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
  Result := ToStream(LText);
end;

// Ekran tanımları veritabanındadır ([system].[Screen*]); istemci açılışta bir kez okur ve önbelleğe alır.
function TEntityV1Service.GetScreens: TStream;
var
  LConnection: TFDConnection;
  LRepository: TScreenDefsRepository;
  LText: string;
begin
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TScreenDefsRepository.Create(LConnection);
    try
      LText := LRepository.ScreensJson(TApiRequestInfo.UsersID);
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
  Result := ToStream(LText);
end;

function TEntityV1Service.ListItems(Name: string; Body: TStream): TStream;
var
  LRequest: TEntityRequest;
  LService: IEntityService;
begin
  LService := TEntityService.Create;
  LRequest := NewRequest(Name, 0, ReadBody(Body));
  try
    Result := LService.GetList(LRequest);
  finally
    LRequest.Free;
  end;
end;

function TEntityV1Service.GetItem(Name: string; Id: Integer; Language: string): TStream;
var
  LData: TJSONObject;
  LRequest: TEntityRequest;
  LService: IEntityService;
begin
  LData := TJSONObject.Create;
  try
    if Language <> '' then
      LData.AddPair(C_FIELD_LANGUAGE, Language);
    LRequest := NewRequest(Name, Id, LData.ToJSON);
  finally
    LData.Free;
  end;
  try
    LService := TEntityService.Create;
    Result   := LService.GetItem(LRequest);
  finally
    LRequest.Free;
  end;
end;

// Geçmiş, eski 'entities/history' ucuyla aynı yoldan okunur: önce kaydın okunabildiği (yetki) denetlenir.
function TEntityV1Service.GetHistory(Name: string; Id: Integer; Language: string): TStream;
var
  LData: TJSONObject;
  LRequest: TEntityRequest;
  LService: IEntityService;
begin
  LData := TJSONObject.Create;
  try
    if Language <> '' then
      LData.AddPair(C_FIELD_LANGUAGE, Language);
    LRequest := NewRequest(Name, Id, LData.ToJSON);
  finally
    LData.Free;
  end;
  try
    LService := TEntityService.Create;
    Result   := LService.GetHistory(LRequest);
  finally
    LRequest.Free;
  end;
end;

function TEntityV1Service.CreateItem(Name: string; Body: TStream): Integer;
var
  LRequest: TEntityRequest;
  LService: IEntityService;
begin
  LService := TEntityService.Create;
  LRequest := NewRequest(Name, 0, ReadBody(Body));
  try
    Result := LService.Save(LRequest);
  finally
    LRequest.Free;
  end;
end;

function TEntityV1Service.UpdateItem(Name: string; Id: Integer; Body: TStream): Integer;
var
  LRequest: TEntityRequest;
  LService: IEntityService;
begin
  if Id <= 0 then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Id is required');
  LService := TEntityService.Create;
  LRequest := NewRequest(Name, Id, ReadBody(Body));
  try
    Result := LService.Save(LRequest);
  finally
    LRequest.Free;
  end;
end;

procedure TEntityV1Service.DeleteItem(Name: string; Id: Integer);
var
  LRequest: TEntityRequest;
  LService: IEntityService;
begin
  LService := TEntityService.Create;
  LRequest := NewRequest(Name, Id, '');
  try
    LService.Delete(LRequest);
  finally
    LRequest.Free;
  end;
end;

initialization
  RegisterServiceType(TEntityV1Service);

end.
