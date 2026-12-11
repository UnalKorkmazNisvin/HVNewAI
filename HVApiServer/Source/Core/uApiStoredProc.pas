unit uApiStoredProc;

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  FireDAC.Stan.Param;

type
  EApiStoredProc = class(Exception);

  /// Saklı yordam çağrıları için ortak yardımcı. Delphi tarafında SQL metni tutulmaz: sorguların
  /// tamamı veritabanındaki yordamlardadır; parametre listesi (ad, tip, uzunluk) Prepare sırasında
  /// sunucudan okunur.
  TApiStoredProc = class
  public
    /// Yordamı hazırlar (parametreleri dolu döner). Çağıran, dönen nesneyi try..finally ile serbest bırakır.
    class function New(AConnection: TFDConnection; const ASchema: string; const AName: string): TFDStoredProc; static;
    /// AName '@' olmadan verilir. Parametre yoksa EApiStoredProc fırlatır: yordamın imzası
    /// değiştiğinde hata sessizce yutulmaz.
    class function Param(AProc: TFDStoredProc; const AName: string): TFDParam; static;
  end;

implementation

const
  C_PARAM_PREFIX = '@';  // SQL Server parametre adları

class function TApiStoredProc.New(AConnection: TFDConnection; const ASchema: string;
  const AName: string): TFDStoredProc;
begin
  Result := TFDStoredProc.Create(nil);
  try
    Result.Connection     := AConnection;
    Result.SchemaName     := ASchema;
    Result.StoredProcName := AName;
    Result.Prepare;
  except
    Result.Free;
    raise;
  end;
end;

class function TApiStoredProc.Param(AProc: TFDStoredProc; const AName: string): TFDParam;
begin
  Result := AProc.FindParam(C_PARAM_PREFIX + AName);
  if Result = nil then
    Result := AProc.FindParam(AName);
  if Result = nil then
    raise EApiStoredProc.CreateFmt('Stored procedure %s.%s has no parameter %s',
      [AProc.SchemaName, AProc.StoredProcName, AName]);
end;

end.
