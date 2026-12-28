unit EntityServiceImp;

interface

uses
  System.Classes,
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  XData.Server.Module,
  XData.Service.Common,
  EntityService,
  uEntityRepository;

type
  [ServiceImplementation]
  TEntityService = class(TInterfacedObject, IEntityService)
  strict private
    function Resolve(ARequest: TEntityRequest): TEntityInfo;
    function ParseData(const AData: string): TJSONObject;
    function ServerValues(const ARequestKind: string; AUseKey: Boolean; AKeyValue: Integer): TEntityServerValues;
    function HashNewPassword(const AInfo: TEntityInfo; AData: TJSONObject): string;
    function ToStream(AJson: TJSONObject): TStream; overload;
    function ToStream(const AText: string): TStream; overload;
  public
    function GetList(ARequest: TEntityRequest): TStream;
    function GetItem(ARequest: TEntityRequest): TStream;
    function Save(ARequest: TEntityRequest): Integer;
    procedure Delete(ARequest: TEntityRequest);
    function SetStatus(ARequest: TEntityRequest): TStream;
    function GetHistory(ARequest: TEntityRequest): TStream;
  end;

implementation

uses
  FireDAC.Comp.Client,
  XData.Sys.Exceptions,
  uApiDatabase,
  uApiLog,
  uApiPasswordPolicy,
  uApiRequestInfo,
  uApiRuntime,
  uNotificationDispatcher,
  uRealtimeHub;

const
  C_HTTP_BAD_REQUEST = 400;
  C_HTTP_NOT_FOUND   = 404;

  C_REQUEST_CREATE = 'CREATE';
  C_REQUEST_UPDATE = 'UPDATE';
  C_REQUEST_DELETE = 'DELETE';

  C_ENTITY_USERS   = 'users';
  // Kaydı anlık olaya çevrilen tablolar (bkz. uRealtimeHub.TRealtimeEvents)
  C_ENTITY_MESSAGES = 'messages';
  C_ENTITY_CHANNELS = 'channels';
  // Kaydı bildirim üretebilen tablolar: bildirim döngüsü beklemeden çalışır (uNotificationDispatcher).
  C_ENTITY_TASKS    = 'tasks';
  C_ENTITY_EVENTS   = 'events';
  C_FIELD_CHANNEL_ID = 'ChannelID';
  C_FIELD_PASSWORD = 'Password';
  C_FIELD_IDS      = 'Ids';
  C_FIELD_STATUS   = 'Status';
  C_CONTENT_TYPE   = 'application/json; charset=utf-8';

function TEntityService.Resolve(ARequest: TEntityRequest): TEntityInfo;
begin
  if ARequest = nil then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Request body is empty');
  if not TEntityRepository.TryFind(ARequest.Entity, Result) then
    raise EXDataHttpException.Create(C_HTTP_NOT_FOUND, 'Unknown entity');
end;

// Data boşsa boş nesne döner. Çağıran, dönen nesneyi serbest bırakır.
function TEntityService.ParseData(const AData: string): TJSONObject;
var
  LValue: TJSONValue;
begin
  if Trim(AData) = '' then
    Exit(TJSONObject.Create);
  LValue := TJSONObject.ParseJSONValue(AData);
  if not (LValue is TJSONObject) then
  begin
    LValue.Free;
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Data must be a JSON object');
  end;
  Result := TJSONObject(LValue);
end;

function TEntityService.ServerValues(const ARequestKind: string; AUseKey: Boolean;
  AKeyValue: Integer): TEntityServerValues;
begin
  Result          := Default(TEntityServerValues);
  Result.UsersID  := TApiRequestInfo.UsersID;
  Result.Terminal := TApiRequestInfo.ClientTerminal;
  Result.Request  := ARequestKind;
  Result.UseKey   := AUseKey;
  Result.KeyValue := AKeyValue;
end;

// Kullanıcı kaydında "Password" doluysa parola kurallarını denetler ve PBKDF2 değerini üretir;
// düz parola veritabanına gitmez ve loglanmaz. Diğer tablolarda ve parola boşken boş döner (parolaya dokunulmaz).
function TEntityService.HashNewPassword(const AInfo: TEntityInfo; AData: TJSONObject): string;
var
  LPassword: string;
  LProblem: string;
begin
  Result := '';
  if not SameText(AInfo.Name, C_ENTITY_USERS) then
    Exit;
  LPassword := AData.GetValue<string>(C_FIELD_PASSWORD, '');
  if LPassword = '' then
    Exit;
  LProblem := TApiPasswordPolicy.Problem(LPassword, TApiRuntime.Settings.MinPasswordLength, C_MAX_PASSWORD_LENGTH,
    TApiPasswordPolicy.UserNames(AData) + [TApiRuntime.Settings.CompanyName]);
  if LProblem <> '' then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, LProblem);
  Result := TApiRuntime.Hasher.Hash(LPassword);
end;

// Akış olduğu gibi yanıt gövdesi olur; XData akışı kendisi serbest bırakır.
function TEntityService.ToStream(AJson: TJSONObject): TStream;
begin
  Result := ToStream(AJson.ToJSON);
end;

function TEntityService.ToStream(const AText: string): TStream;
begin
  Result          := TStringStream.Create(AText, TEncoding.UTF8);
  Result.Position := 0;
  TXDataOperationContext.Current.Response.Headers.SetValue('content-type', C_CONTENT_TYPE);
end;

// Sayfalama isteğe bağlıdır: Data içinde Search, SortBy, Page, PageSize gönderilir ve yordamın aynı adlı
// parametreleri varsa onlara gider (BindParams). Yanıt: {"items":[...],"total":n}.
function TEntityService.GetList(ARequest: TEntityRequest): TStream;
var
  LConnection: TFDConnection;
  LData: TJSONObject;
  LInfo: TEntityInfo;
  LRepository: TEntityRepository;
  LText: string;
begin
  LInfo := Resolve(ARequest);
  if LInfo.ListProc = '' then
    raise EXDataHttpException.Create(C_HTTP_NOT_FOUND, 'This entity has no list endpoint');
  LData := ParseData(ARequest.Data);
  try
    LConnection := TApiDatabase.NewConnection;
    try
      LRepository := TEntityRepository.Create(LConnection);
      try
        try
          LText := LRepository.ListJson(LInfo, LData, ServerValues('', False, 0));
        except
          on E: EEntityData do
            raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, E.Message);
        end;
      finally
        LRepository.Free;
      end;
    finally
      LConnection.Free;
    end;
  finally
    LData.Free;
  end;
  Result := ToStream(LText);
end;

function TEntityService.GetItem(ARequest: TEntityRequest): TStream;
var
  LConnection: TFDConnection;
  LData: TJSONObject;
  LFound: Boolean;
  LInfo: TEntityInfo;
  LJson: TJSONObject;
  LRepository: TEntityRepository;
begin
  LInfo := Resolve(ARequest);
  if LInfo.ItemProc = '' then
    raise EXDataHttpException.Create(C_HTTP_NOT_FOUND, 'This entity has no item endpoint');
  if ARequest.Id <= 0 then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Id is required');
  LData := ParseData(ARequest.Data);
  try
    LJson := TJSONObject.Create;
    try
      LConnection := TApiDatabase.NewConnection;
      try
        LRepository := TEntityRepository.Create(LConnection);
        try
          LFound := LRepository.FillItem(LInfo, LData, ServerValues('', True, ARequest.Id), LJson);
        finally
          LRepository.Free;
        end;
      finally
        LConnection.Free;
      end;
      if not LFound then
        raise EXDataHttpException.Create(C_HTTP_NOT_FOUND, 'Record not found');
      Result := ToStream(LJson);
    finally
      LJson.Free;
    end;
  finally
    LData.Free;
  end;
end;

function TEntityService.Save(ARequest: TEntityRequest): Integer;
var
  LAudience: TArray<Integer>;
  LConnection: TFDConnection;
  LData: TJSONObject;
  LInfo: TEntityInfo;
  LRepository: TEntityRepository;
  LValues: TEntityServerValues;
begin
  LInfo := Resolve(ARequest);
  if LInfo.CrudProc = '' then
    raise EXDataHttpException.Create(C_HTTP_NOT_FOUND, 'This entity is read-only');
  LData := ParseData(ARequest.Data);
  try
    if ARequest.Id > 0 then
      LValues := ServerValues(C_REQUEST_UPDATE, True, ARequest.Id)
    else
      LValues := ServerValues(C_REQUEST_CREATE, True, 0);
    LValues.PasswordHash := HashNewPassword(LInfo, LData);
    LConnection := TApiDatabase.NewConnection;
    try
      LRepository := TEntityRepository.Create(LConnection);
      try
        // Güncellemede üyelikten çıkarılanlar da olayı alsın diye önceki dinleyiciler saklanır.
        LAudience := nil;
        if (ARequest.Id > 0) and SameText(LInfo.Name, C_ENTITY_CHANNELS) then
          LAudience := TRealtimeEvents.AudienceBefore(LConnection, ARequest.Id);
        try
          Result := LRepository.Save(LInfo, LData, LValues);
        except
          on E: EEntityData do
            raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, E.Message);
        end;
        // Mesajlaşma kayıtları üyelere anlık bildirilir (kayıt tamamlandıktan sonra; olay gönderilemezse
        // kayıt geçerli kalır).
        if SameText(LInfo.Name, C_ENTITY_MESSAGES) then
          TRealtimeEvents.MessagePosted(LConnection, LData.GetValue<Integer>(C_FIELD_CHANNEL_ID, 0), Result,
            LValues.UsersID)
        else if SameText(LInfo.Name, C_ENTITY_CHANNELS) then
          TRealtimeEvents.ChannelChanged(LConnection, Result, LAudience)
        else if SameText(LInfo.Name, C_ENTITY_TASKS) or SameText(LInfo.Name, C_ENTITY_EVENTS) then
          TNotificationDispatcher.Wake;
      finally
        LRepository.Free;
      end;
    finally
      LConnection.Free;
    end;
  finally
    LData.Free;
  end;
  TApiLog.Info(Format('Entity saved. Entity=%s Request=%s Id=%d UsersID=%d',
    [LInfo.Name, LValues.Request, Result, LValues.UsersID]));
end;

procedure TEntityService.Delete(ARequest: TEntityRequest);
var
  LAudience: TArray<Integer>;
  LConnection: TFDConnection;
  LInfo: TEntityInfo;
  LRepository: TEntityRepository;
  LValues: TEntityServerValues;
begin
  LInfo := Resolve(ARequest);
  if LInfo.CrudProc = '' then
    raise EXDataHttpException.Create(C_HTTP_NOT_FOUND, 'This entity is read-only');
  if ARequest.Id <= 0 then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Id is required');
  LValues     := ServerValues(C_REQUEST_DELETE, True, ARequest.Id);
  LConnection := TApiDatabase.NewConnection;
  try
    LRepository := TEntityRepository.Create(LConnection);
    try
      // Silinen konuşmanın dinleyici listesi silmeden sonra boştur (Active = 9): önceden okunur.
      LAudience := nil;
      if SameText(LInfo.Name, C_ENTITY_CHANNELS) then
        LAudience := TRealtimeEvents.AudienceBefore(LConnection, ARequest.Id);
      // Silmede alan değerleri gerekmez; anahtar dışındaki parametreler NULL gider.
      LRepository.Save(LInfo, nil, LValues);
      if SameText(LInfo.Name, C_ENTITY_CHANNELS) then
        TRealtimeEvents.ChannelChanged(LConnection, ARequest.Id, LAudience);
    finally
      LRepository.Free;
    end;
  finally
    LConnection.Free;
  end;
  TApiLog.Info(Format('Entity deleted. Entity=%s Id=%d UsersID=%d', [LInfo.Name, ARequest.Id, LValues.UsersID]));
end;

// Toplu durum: seçilen kayıtlar [system].[SetRecordStatus] ile tek UPDATE'te değişir (yetki ve tablo listesi
// yordamda). Ids dizi değilse ya da Status yoksa 400.
function TEntityService.SetStatus(ARequest: TEntityRequest): TStream;
var
  LConnection: TFDConnection;
  LData: TJSONObject;
  LIds: TJSONValue;
  LInfo: TEntityInfo;
  LRepository: TEntityRepository;
  LStatus: Integer;
  LText: string;
  LValues: TEntityServerValues;
begin
  LInfo := Resolve(ARequest);
  if LInfo.CrudProc = '' then
    raise EXDataHttpException.Create(C_HTTP_NOT_FOUND, 'This entity is read-only');
  LData := ParseData(ARequest.Data);
  try
    LIds := LData.GetValue(C_FIELD_IDS);
    if not (LIds is TJSONArray) or (LData.GetValue(C_FIELD_STATUS) = nil) then
      raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Data must contain "Ids" (array) and "Status"');
    LStatus     := LData.GetValue<Integer>(C_FIELD_STATUS);
    LValues     := ServerValues(C_REQUEST_UPDATE, False, 0);
    LConnection := TApiDatabase.NewConnection;
    try
      LRepository := TEntityRepository.Create(LConnection);
      try
        try
          LText := LRepository.SetStatusJson(LInfo, LIds.ToJSON, LStatus, LValues);
        except
          on E: EEntityData do
            raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, E.Message);
        end;
      finally
        LRepository.Free;
      end;
    finally
      LConnection.Free;
    end;
    TApiLog.Info(Format('Entity status changed. Entity=%s Status=%d Count=%d UsersID=%d Result=%s',
      [LInfo.Name, LStatus, TJSONArray(LIds).Count, LValues.UsersID, LText]));
  finally
    LData.Free;
  end;
  Result := ToStream(LText);
end;

// Yetki item ucununkiyle aynıdır: kayıt Get…Item yordamıyla okunabiliyorsa geçmişi verilir. Data item
// yordamının süzgeçleri içindir (ör. Language).
function TEntityService.GetHistory(ARequest: TEntityRequest): TStream;
var
  LConnection: TFDConnection;
  LData: TJSONObject;
  LInfo: TEntityInfo;
  LItem: TJSONObject;
  LRepository: TEntityRepository;
  LText: string;
begin
  LInfo := Resolve(ARequest);
  if (LInfo.ItemProc = '') or (LInfo.KeyParam = '') then
    raise EXDataHttpException.Create(C_HTTP_NOT_FOUND, 'This entity has no history');
  if ARequest.Id <= 0 then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'Id is required');
  LData := ParseData(ARequest.Data);
  try
    LItem := TJSONObject.Create;
    try
      LConnection := TApiDatabase.NewConnection;
      try
        LRepository := TEntityRepository.Create(LConnection);
        try
          if not LRepository.FillItem(LInfo, LData, ServerValues('', True, ARequest.Id), LItem) then
            raise EXDataHttpException.Create(C_HTTP_NOT_FOUND, 'Record not found');
          LText := LRepository.HistoryJson(LInfo, ARequest.Id);
        finally
          LRepository.Free;
        end;
      finally
        LConnection.Free;
      end;
    finally
      LItem.Free;
    end;
  finally
    LData.Free;
  end;
  Result := ToStream(LText);
end;

initialization
  RegisterServiceType(TEntityService);

end.
