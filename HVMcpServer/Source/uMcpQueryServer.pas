unit uMcpQueryServer;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Rtti,
  Data.DB,
  FireDAC.Comp.Client,
  TMS.MCP.Server;

type
  TMcpDbSettings = record
    Server: string;
    Database: string;
    /// Boşsa Windows kimliğiyle bağlanılır.
    UserName: string;
    Password: string;
    TrustServerCertificate: Boolean;
  end;

  /// Tek aracı olan MCP sunucusu: "query" (salt okunur SELECT). Şema bilgisi de aynı araçla okunur
  /// (INFORMATION_SCHEMA, sys.columns, sys.sql_modules ...); bu yüzden ayrı şema araçları yoktur.
  ///   LServer := TMcpQueryServer.Create(LSettings);
  ///   LServer.Run;   // stdin kapanana kadar döner
  /// Her sorgu TSqlGuard'dan geçer, geri alınan bir transaction içinde çalışır ve satır sayısı
  /// sınırlıdır (varsayılan 200, en çok 2000).
  TMcpQueryServer = class
  strict private
    FConnection: TFDConnection;
    FServer: TTMSMCPServer;
    procedure Configure(const ASettings: TMcpDbSettings);
    function FieldToJson(AField: TField): TJSONValue;
    function QueryToJson(const ASql: string; AMaxRows: Integer): string;
    procedure RegisterTools;
    function ToolQuery(const Args: array of TValue): TValue;
  public
    constructor Create(const ASettings: TMcpDbSettings);
    destructor Destroy; override;
    procedure Run;
  end;

implementation

uses
  System.Math,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Stan.Param,
  FireDAC.Stan.Error,
  FireDAC.DApt,
  FireDAC.Phys,
  FireDAC.Phys.MSSQL,
  FireDAC.Phys.MSSQLDef,
  FireDAC.ConsoleUI.Wait,
  TMS.MCP.Tools,
  TMS.MCP.Helpers,
  TMS.MCP.Transport.STDIO,
  uMcpSqlGuard;

const
  C_SERVER_NAME      = 'HVMcpServer';
  C_SERVER_VERSION   = '1.0.0';
  C_APPLICATION_NAME = 'HVMcpServer';
  C_DRIVER_ID        = 'MSSQL';

  C_TOOL_QUERY       = 'query';
  C_TOOL_DESCRIPTION =
    'Run ONE read-only T-SQL SELECT statement against the HAPPYCORES SQL Server database and get the rows ' +
    'as JSON: {"columns":[..],"rows":[[..],..],"rowCount":n,"truncated":bool}. Use it for data and for ' +
    'metadata (INFORMATION_SCHEMA views, sys.columns, sys.sql_modules for procedure text). Only SELECT / ' +
    'WITH is accepted; no comments, no multiple statements. Always select only the columns and rows you ' +
    'need (TOP / WHERE).';
  C_PROP_SQL              = 'sql';
  C_PROP_SQL_DESCRIPTION  = 'A single SELECT (or WITH ... SELECT) statement in T-SQL.';
  C_PROP_MAX_ROWS         = 'max_rows';
  C_PROP_MAX_ROWS_DESCRIPTION = 'Maximum number of rows to return. Default 200, maximum 2000.';

  C_DEFAULT_ROWS     = 200;
  C_MAX_ROWS         = 2000;
  C_LOGIN_TIMEOUT_S  = 15;
  C_QUERY_TIMEOUT_MS = 30000;
  C_FORMAT_DATE      = 'yyyy-mm-dd';
  C_FORMAT_DATE_TIME = 'yyyy-mm-dd hh:nn:ss';
  C_BINARY_TEXT      = '<binary>';

constructor TMcpQueryServer.Create(const ASettings: TMcpDbSettings);
begin
  inherited Create;
  FConnection := TFDConnection.Create(nil);
  Configure(ASettings);
  // Bağlantı hatası sunucu başlamadan görülsün diye burada açılır.
  FConnection.Connected := True;
  FServer               := TTMSMCPServer.Create(nil);
  FServer.ServerName    := C_SERVER_NAME;
  FServer.ServerVersion := C_SERVER_VERSION;
  RegisterTools;
end;

destructor TMcpQueryServer.Destroy;
begin
  FServer.Free;
  FConnection.Free;
  inherited;
end;

procedure TMcpQueryServer.Configure(const ASettings: TMcpDbSettings);
begin
  FConnection.LoginPrompt := False;
  FConnection.Params.Clear;
  FConnection.Params.DriverID := C_DRIVER_ID;
  FConnection.Params.Values['Server']          := ASettings.Server;
  FConnection.Params.Values['Database']        := ASettings.Database;
  FConnection.Params.Values['ApplicationName'] := C_APPLICATION_NAME;
  FConnection.Params.Values['LoginTimeout']    := IntToStr(C_LOGIN_TIMEOUT_S);
  if ASettings.UserName = '' then
    FConnection.Params.Values['OSAuthent'] := 'Yes'
  else
  begin
    FConnection.Params.Values['OSAuthent'] := 'No';
    FConnection.Params.Values['User_Name'] := ASettings.UserName;
    FConnection.Params.Values['Password']  := ASettings.Password;
  end;
  // ODBC Driver 18 bağlantıyı şifreler ve sunucu sertifikasını doğrular; yerel sunucuda sertifika
  // güvenilir değilse -trust ile doğrulama kapatılır.
  if ASettings.TrustServerCertificate then
    FConnection.Params.Values['ODBCAdvanced'] := 'TrustServerCertificate=yes';
  // Claude uygulaması açık kaldıkça süreç yaşar; kopan bağlantı sonraki sorguda yeniden kurulur.
  FConnection.ResourceOptions.AutoReconnect := True;
end;

procedure TMcpQueryServer.RegisterTools;
var
  LProperty: TTMSMCPToolProperty;
  LTool: TTMSMCPTool;
begin
  FServer.Tools.RegisterTool(C_TOOL_QUERY, C_TOOL_DESCRIPTION, ToolQuery);
  LTool := FServer.Tools.FindByName(C_TOOL_QUERY);
  // Özelliklerin sırası, ToolQuery'ye gelen Args dizisinin sırasıdır.
  LProperty              := LTool.Properties.Add;
  LProperty.Name         := C_PROP_SQL;
  LProperty.Description  := C_PROP_SQL_DESCRIPTION;
  LProperty.PropertyType := TTMSMCPToolPropertyType.ptString;
  LProperty.Required     := True;
  LProperty              := LTool.Properties.Add;
  LProperty.Name         := C_PROP_MAX_ROWS;
  LProperty.Description  := C_PROP_MAX_ROWS_DESCRIPTION;
  LProperty.PropertyType := TTMSMCPToolPropertyType.ptInteger;
  LProperty.Required     := False;
end;

procedure TMcpQueryServer.Run;
begin
  FServer.Start;
  FServer.Run;
end;

// Alanın değeri JSON'a çevrilir. İkili alanlar (rowversion, varbinary, image) içerikleriyle değil
// sabit bir metinle gösterilir.
function TMcpQueryServer.FieldToJson(AField: TField): TJSONValue;
begin
  if AField.IsNull then
    Result := TJSONNull.Create
  else
  begin
    case AField.DataType of
      ftSmallint, ftInteger, ftWord, ftByte, ftShortint, ftLongWord, ftLargeint, ftAutoInc:
        Result := TJSONNumber.Create(AField.AsLargeInt);
      ftFloat, ftCurrency, ftBCD, ftFMTBcd, ftSingle, ftExtended:
        Result := TJSONNumber.Create(AField.AsFloat);
      ftBoolean:
        Result := TJSONBool.Create(AField.AsBoolean);
      ftDate:
        Result := TJSONString.Create(FormatDateTime(C_FORMAT_DATE, AField.AsDateTime));
      ftDateTime, ftTimeStamp:
        Result := TJSONString.Create(FormatDateTime(C_FORMAT_DATE_TIME, AField.AsDateTime));
      ftBytes, ftVarBytes, ftBlob, ftGraphic:
        Result := TJSONString.Create(C_BINARY_TEXT);
    else
      Result := TJSONString.Create(AField.AsString);
    end;
  end;
end;

// Sorguyu çalıştırır ve en çok AMaxRows satırı JSON metni olarak döndürür. Sorgu, sonunda geri
// alınan bir transaction içinde çalışır: denetimden kaçan bir yazma olsa bile kalıcı olmaz.
function TMcpQueryServer.QueryToJson(const ASql: string; AMaxRows: Integer): string;
var
  LColumns: TJSONArray;
  LCount: Integer;
  LIndex: Integer;
  LJson: TJSONObject;
  LQuery: TFDQuery;
  LRow: TJSONArray;
  LRows: TJSONArray;
begin
  LJson := TJSONObject.Create;
  try
    LColumns := TJSONArray.Create;
    LJson.AddPair('columns', LColumns);
    LRows := TJSONArray.Create;
    LJson.AddPair('rows', LRows);
    LQuery := TFDQuery.Create(nil);
    try
      LQuery.Connection                     := FConnection;
      LQuery.FetchOptions.Unidirectional    := True;
      LQuery.FetchOptions.RowsetSize        := Min(AMaxRows + 1, C_MAX_ROWS + 1);
      LQuery.ResourceOptions.CmdExecTimeout := C_QUERY_TIMEOUT_MS;
      // Metin sunucuya olduğu gibi gider: ':' ve '!' FireDAC parametresi / makrosu sayılmaz.
      LQuery.ResourceOptions.ParamCreate    := False;
      LQuery.ResourceOptions.MacroCreate    := False;
      LQuery.ResourceOptions.EscapeExpand   := False;
      LQuery.SQL.Text                       := ASql;
      FConnection.StartTransaction;
      try
        LQuery.Open;
        for LIndex := 0 to LQuery.FieldCount - 1 do
          LColumns.Add(LQuery.Fields[LIndex].FieldName);
        LCount := 0;
        while not LQuery.Eof and (LCount < AMaxRows) do
        begin
          LRow := TJSONArray.Create;
          LRows.AddElement(LRow);
          for LIndex := 0 to LQuery.FieldCount - 1 do
            LRow.AddElement(FieldToJson(LQuery.Fields[LIndex]));
          Inc(LCount);
          LQuery.Next;
        end;
        LJson.AddPair('rowCount', TJSONNumber.Create(LCount));
        LJson.AddPair('truncated', TJSONBool.Create(not LQuery.Eof));
        LQuery.Close;
      finally
        FConnection.Rollback;
      end;
    finally
      LQuery.Free;
    end;
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

function TMcpQueryServer.ToolQuery(const Args: array of TValue): TValue;
var
  LMaxRows: Integer;
  LReason: string;
  LSql: string;
  LText: string;
begin
  if (Length(Args) < 1) or Args[0].IsEmpty then
    RaiseJsonRpcError(TTMSMCPErrorCode.ecInvalidParams, 'Missing parameter: sql');
  LSql := Args[0].AsString;
  if not TSqlGuard.IsReadOnly(LSql, LReason) then
    RaiseJsonRpcError(TTMSMCPErrorCode.ecInvalidParams, LReason);
  LMaxRows := C_DEFAULT_ROWS;
  if (Length(Args) > 1) and not Args[1].IsEmpty then
    LMaxRows := EnsureRange(Args[1].AsInteger, 1, C_MAX_ROWS);
  LText := '';
  try
    LText := QueryToJson(LSql, LMaxRows);
  except
    on E: Exception do
      RaiseJsonRpcError(TTMSMCPErrorCode.ecOperationFailed, 'Query failed: ' + E.Message);
  end;
  Result := TValue.From<string>(LText);
end;

end.
