unit HotelFileServiceImp;

interface

uses
  System.Classes,
  System.SysUtils,
  XData.Server.Module,
  XData.Service.Common,
  HotelFileService;

type
  [ServiceImplementation]
  THotelFileService = class(TInterfacedObject, IHotelFileService)
  strict private
    function ReadFileBody(ABody: TStream): TBytesStream;
  public
    function Upload(HotelID: Integer; FileName: string; FileDetail: string; FileOrder: Integer;
      Body: TStream): Integer;
    function GetContent(FileID: Integer): TStream;
  end;

implementation

uses
  Data.DB,
  System.NetEncoding,
  FireDAC.Comp.Client,
  FireDAC.Stan.Param,
  XData.Sys.Exceptions,
  uApiDatabase,
  uApiLog,
  uApiRequestInfo,
  uApiStoredProc;

const
  C_HTTP_BAD_REQUEST     = 400;
  C_HTTP_NOT_FOUND       = 404;
  C_HTTP_TOO_LARGE       = 413;
  C_SCHEMA               = 'common';
  C_PROC_CRUD            = 'CrudHotelFiles';
  C_PROC_CONTENT         = 'GetHotelFileContent';
  C_REQUEST_CREATE       = 'CREATE';
  C_MAX_BYTES            = 10485760;   // 10 MB; yordam da denetler (CrudHotelFiles)
  C_READ_CHUNK           = 65536;
  C_MAX_FILE_NAME        = 80;
  C_MAX_FILE_DETAIL      = 512;
  C_MAX_USER_TERMINAL    = 60;
  C_RESULT_OK            = 1;
  C_CONTENT_TYPE_BINARY  = 'application/octet-stream';
  C_HEADER_CONTENT_TYPE  = 'content-type';
  C_HEADER_DISPOSITION   = 'content-disposition';
  C_HEADER_SHA256        = 'x-hv-sha256';

// Gövdeyi en çok C_MAX_BYTES + 1 bayt okur: sınırı aşan dosya belleğe tamamen alınmadan 413 ile reddedilir.
// Akış XData'nındır; serbest bırakılmaz.
function THotelFileService.ReadFileBody(ABody: TStream): TBytesStream;
var
  LChunk: TBytes;
  LRead: Integer;
begin
  Result := TBytesStream.Create;
  try
    if ABody <> nil then
    begin
      SetLength(LChunk, C_READ_CHUNK);
      repeat
        LRead := ABody.Read(LChunk[0], Length(LChunk));
        if LRead > 0 then
          Result.WriteBuffer(LChunk[0], LRead);
        if Result.Size > C_MAX_BYTES then
          raise EXDataHttpException.Create(C_HTTP_TOO_LARGE, 'The file is larger than 10 MB');
      until LRead <= 0;
    end;
    if Result.Size = 0 then
      raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'The file is empty');
    Result.Position := 0;
  except
    Result.Free;
    raise;
  end;
end;

function THotelFileService.Upload(HotelID: Integer; FileName: string; FileDetail: string; FileOrder: Integer;
  Body: TStream): Integer;
var
  LConnection: TFDConnection;
  LData: TBytesStream;
  LProc: TFDStoredProc;
  LResult: Integer;
  LSize: Int64;
begin
  FileName := ExtractFileName(Trim(FileName));
  if (HotelID <= 0) or (FileName = '') then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'HotelID and FileName are required');
  LData := ReadFileBody(Body);
  try
    LSize       := LData.Size;
    LConnection := TApiDatabase.NewConnection;
    try
      LProc := TApiStoredProc.New(LConnection, C_SCHEMA, C_PROC_CRUD);
      try
        TApiStoredProc.Param(LProc, 'FileID').Value     := 0;
        TApiStoredProc.Param(LProc, 'HotelID').Value    := HotelID;
        TApiStoredProc.Param(LProc, 'FilePath').Value   := Copy(FileName, 1, C_MAX_FILE_NAME);
        TApiStoredProc.Param(LProc, 'FileDetail').Value := Copy(FileDetail, 1, C_MAX_FILE_DETAIL);
        if FileOrder > 0 then
          TApiStoredProc.Param(LProc, 'FileOrder').Value := FileOrder
        else
          TApiStoredProc.Param(LProc, 'FileOrder').Clear;
        TApiStoredProc.Param(LProc, 'FileData').LoadFromStream(LData, ftBlob);
        TApiStoredProc.Param(LProc, 'UserId').Value       := TApiRequestInfo.UsersID;
        TApiStoredProc.Param(LProc, 'UserTerminal').Value :=
          Copy(TApiRequestInfo.ClientTerminal, 1, C_MAX_USER_TERMINAL);
        TApiStoredProc.Param(LProc, 'Request').Value := C_REQUEST_CREATE;
        LProc.Open;
        if LProc.Eof then
          raise Exception.CreateFmt('%s returned no result', [C_PROC_CRUD]);
        LResult := LProc.FieldByName('RequestResult').AsInteger;
        Result  := LProc.FieldByName('ItemID').AsInteger;
        if LResult <> C_RESULT_OK then
          raise Exception.CreateFmt('%s failed (result %d)', [C_PROC_CRUD, LResult]);
      finally
        LProc.Free;
      end;
    finally
      LConnection.Free;
    end;
  finally
    LData.Free;
  end;
  TApiLog.Info(Format('Hotel file uploaded. FileID=%d HotelID=%d Size=%d UsersID=%d',
    [Result, HotelID, LSize, TApiRequestInfo.UsersID]));
end;

// Yanıt dosyanın kendisidir; XData dönen akışı kendisi serbest bırakır. Dosya en çok 10 MB olduğu için
// bellekte tutulur.
function THotelFileService.GetContent(FileID: Integer): TStream;
var
  LConnection: TFDConnection;
  LFileName: string;
  LProc: TFDStoredProc;
  LSha: string;
begin
  if FileID <= 0 then
    raise EXDataHttpException.Create(C_HTTP_BAD_REQUEST, 'FileID is required');
  LConnection := TApiDatabase.NewConnection;
  try
    LProc := TApiStoredProc.New(LConnection, C_SCHEMA, C_PROC_CONTENT);
    try
      TApiStoredProc.Param(LProc, 'UserId').Value := TApiRequestInfo.UsersID;
      TApiStoredProc.Param(LProc, 'FileID').Value := FileID;
      LProc.Open;
      if LProc.Eof then
        raise EXDataHttpException.Create(C_HTTP_NOT_FOUND, 'Record not found');
      LFileName := LProc.FieldByName('FilePath').AsString;
      LSha      := LProc.FieldByName('Sha256').AsString;
      Result    := TBytesStream.Create(LProc.FieldByName('Content').AsBytes);
    finally
      LProc.Free;
    end;
  finally
    LConnection.Free;
  end;
  TXDataOperationContext.Current.Response.Headers.SetValue(C_HEADER_CONTENT_TYPE, C_CONTENT_TYPE_BINARY);
  // RFC 6266 / 5987: Türkçe karakterli ad filename* ile UTF-8 gider; eski istemciler için ASCII filename.
  TXDataOperationContext.Current.Response.Headers.SetValue(C_HEADER_DISPOSITION,
    Format('attachment; filename="%s"; filename*=UTF-8''''%s',
      [StringReplace(LFileName, '"', '', [rfReplaceAll]), TNetEncoding.URL.EncodePath(LFileName)]));
  if LSha <> '' then
    TXDataOperationContext.Current.Response.Headers.SetValue(C_HEADER_SHA256, LSha);
end;

initialization
  RegisterServiceType(THotelFileService);

end.
