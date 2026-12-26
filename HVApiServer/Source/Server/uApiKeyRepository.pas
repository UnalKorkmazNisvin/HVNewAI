unit uApiKeyRepository;

interface

uses
  FireDAC.Comp.Client,
  uApiKeys;

type
  TApiKeyRow = record
    ApiKeyID: Integer;
    OperatorName: string;
    KeyName: string;
    KeyHint: string;
    PerMinute: Integer;
    /// UTC; 0: yok
    CreatedAt: TDateTime;
    ExpiresAt: TDateTime;
    LastUsedAt: TDateTime;
    /// 0 geçerli, 1 iptal, 2 süresi doldu
    State: Integer;
  end;

  TApiKeyOperator = record
    OperatorID: Integer;
    OperatorName: string;
  end;

  /// [auth].[ApiKey] yordamları (Sql\114). HVApiServer geçerli anahtarları okur, HVApiManager anahtar üretir.
  TApiKeyRepository = class
  strict private
    FConnection: TFDConnection;
  public
    constructor Create(AConnection: TFDConnection);
    /// AExpiresAt UTC; 0: süresiz
    procedure Add(AOperatorID: Integer; const AKeyName, AKey: string; APerMinute: Integer; AExpiresAt: TDateTime;
      const AUser: string);
    function List: TArray<TApiKeyRow>;
    function ListActive: TArray<TApiKeyInfo>;
    function ListOperators: TArray<TApiKeyOperator>;
    procedure Revoke(AApiKeyID: Integer; const AUser: string);
    procedure Touch(const AApiKeyIDs: TArray<Integer>);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  FireDAC.Stan.Param,
  uApiStoredProc;

const
  C_SCHEMA = 'auth';
  C_PROC_ACTIVE = 'GetActiveApiKeys';
  C_PROC_CREATE = 'CreateApiKey';
  C_PROC_LIST = 'GetApiKeyList';
  C_PROC_OPERATORS = 'GetApiKeyOperators';
  C_PROC_REVOKE = 'RevokeApiKey';
  C_PROC_TOUCH = 'TouchApiKeys';

constructor TApiKeyRepository.Create(AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

procedure TApiKeyRepository.Add(AOperatorID: Integer; const AKeyName, AKey: string; APerMinute: Integer;
  AExpiresAt: TDateTime; const AUser: string);
var
  LProc: TFDStoredProc;
begin
  LProc := TApiStoredProc.New(FConnection, C_SCHEMA, C_PROC_CREATE);
  try
    TApiStoredProc.Param(LProc, 'OperatorID').AsInteger := AOperatorID;
    TApiStoredProc.Param(LProc, 'KeyName').Value := AKeyName;
    TApiStoredProc.Param(LProc, 'KeyHint').Value := TApiKeys.HintOf(AKey);
    TApiStoredProc.Param(LProc, 'KeyHash').Value := TApiKeys.HashOf(AKey);
    TApiStoredProc.Param(LProc, 'PerMinute').AsInteger := APerMinute;
    if AExpiresAt > 0 then
      TApiStoredProc.Param(LProc, 'ExpiresAt').Value := AExpiresAt
    else
      TApiStoredProc.Param(LProc, 'ExpiresAt').Clear;
    TApiStoredProc.Param(LProc, 'CreatedBy').Value := AUser;
    LProc.Open;
  finally
    LProc.Free;
  end;
end;

function TApiKeyRepository.List: TArray<TApiKeyRow>;
var
  LProc: TFDStoredProc;
  LRow: TApiKeyRow;
  LRows: TList<TApiKeyRow>;
begin
  LRows := TList<TApiKeyRow>.Create;
  try
    LProc := TApiStoredProc.New(FConnection, C_SCHEMA, C_PROC_LIST);
    try
      LProc.Open;
      while not LProc.Eof do
      begin
        LRow := Default(TApiKeyRow);
        LRow.ApiKeyID := LProc.FieldByName('ApiKeyID').AsInteger;
        LRow.OperatorName := LProc.FieldByName('OperatorName').AsString;
        LRow.KeyName := LProc.FieldByName('KeyName').AsString;
        LRow.KeyHint := LProc.FieldByName('KeyHint').AsString;
        LRow.PerMinute := LProc.FieldByName('PerMinute').AsInteger;
        LRow.CreatedAt := LProc.FieldByName('CreatedAt').AsDateTime;
        LRow.ExpiresAt := LProc.FieldByName('ExpiresAt').AsDateTime;
        LRow.LastUsedAt := LProc.FieldByName('LastUsedAt').AsDateTime;
        LRow.State := LProc.FieldByName('State').AsInteger;
        LRows.Add(LRow);
        LProc.Next;
      end;
    finally
      LProc.Free;
    end;
    Result := LRows.ToArray;
  finally
    LRows.Free;
  end;
end;

function TApiKeyRepository.ListActive: TArray<TApiKeyInfo>;
var
  LInfo: TApiKeyInfo;
  LInfos: TList<TApiKeyInfo>;
  LProc: TFDStoredProc;
begin
  LInfos := TList<TApiKeyInfo>.Create;
  try
    LProc := TApiStoredProc.New(FConnection, C_SCHEMA, C_PROC_ACTIVE);
    try
      LProc.Open;
      while not LProc.Eof do
      begin
        LInfo.ApiKeyID := LProc.FieldByName('ApiKeyID').AsInteger;
        LInfo.OperatorID := LProc.FieldByName('OperatorID').AsInteger;
        LInfo.PerMinute := LProc.FieldByName('PerMinute').AsInteger;
        LInfo.KeyHash := LProc.FieldByName('KeyHash').AsString;
        LInfos.Add(LInfo);
        LProc.Next;
      end;
    finally
      LProc.Free;
    end;
    Result := LInfos.ToArray;
  finally
    LInfos.Free;
  end;
end;

function TApiKeyRepository.ListOperators: TArray<TApiKeyOperator>;
var
  LOperator: TApiKeyOperator;
  LOperators: TList<TApiKeyOperator>;
  LProc: TFDStoredProc;
begin
  LOperators := TList<TApiKeyOperator>.Create;
  try
    LProc := TApiStoredProc.New(FConnection, C_SCHEMA, C_PROC_OPERATORS);
    try
      LProc.Open;
      while not LProc.Eof do
      begin
        LOperator.OperatorID := LProc.FieldByName('OperatorID').AsInteger;
        LOperator.OperatorName := LProc.FieldByName('OperatorName').AsString;
        LOperators.Add(LOperator);
        LProc.Next;
      end;
    finally
      LProc.Free;
    end;
    Result := LOperators.ToArray;
  finally
    LOperators.Free;
  end;
end;

procedure TApiKeyRepository.Revoke(AApiKeyID: Integer; const AUser: string);
var
  LProc: TFDStoredProc;
begin
  LProc := TApiStoredProc.New(FConnection, C_SCHEMA, C_PROC_REVOKE);
  try
    TApiStoredProc.Param(LProc, 'ApiKeyID').AsInteger := AApiKeyID;
    TApiStoredProc.Param(LProc, 'RevokedBy').Value := AUser;
    LProc.Open;
  finally
    LProc.Free;
  end;
end;

procedure TApiKeyRepository.Touch(const AApiKeyIDs: TArray<Integer>);
var
  LIDs: TArray<string>;
  LIndex: Integer;
  LProc: TFDStoredProc;
begin
  if AApiKeyIDs <> nil then
  begin
    SetLength(LIDs, Length(AApiKeyIDs));
    for LIndex := 0 to High(AApiKeyIDs) do
      LIDs[LIndex] := AApiKeyIDs[LIndex].ToString;
    LProc := TApiStoredProc.New(FConnection, C_SCHEMA, C_PROC_TOUCH);
    try
      TApiStoredProc.Param(LProc, 'ApiKeyIDs').Value := string.Join(',', LIDs);
      LProc.ExecProc;
    finally
      LProc.Free;
    end;
  end;
end;

end.
