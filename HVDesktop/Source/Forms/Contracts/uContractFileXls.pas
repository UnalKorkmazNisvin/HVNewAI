unit uContractFileXls;

interface

uses
  uContractFileReader;

type
  /// Excel dosyasından kontrat okur. Dosya FlexCel ile açılır: Excel gerekmez, makrolar çalışmaz, formüller yeniden
  /// hesaplanmaz.
  TContractFileXls = class
  public
    /// Dosyada kontrat sayfası yoksa False döner; ASheets dosyanın sayfa adlarıdır. Açılamayan dosyada istisna verir.
    class function TryRead(const AFileName: string; out AFile: TContractFile; out ASheets: string): Boolean; static;
  end;

implementation

uses
  VCL.FlexCel.Core,
  FlexCel.XlsAdapter,
  uContractFileLayout;

type
  TSheetCell = record
    IsNumber: Boolean;
    Number: Double;
    Text: string;
  end;

  /// Sayfanın bellekteki kopyası; okuyucu aynı hücrelere defalarca bakar.
  TXlsContractSheet = class(TInterfacedObject, IContractSheet)
  strict private
    FCells: TArray<TArray<TSheetCell>>;
    FColCount: Integer;
    function Contains(ARow: Integer; ACol: Integer): Boolean;
  public
    constructor Create(AXls: TXlsFile);
    function ColCount: Integer;
    function RowCount: Integer;
    function Text(ARow: Integer; ACol: Integer): string;
    function TryNumber(ARow: Integer; ACol: Integer; out AValue: Double): Boolean;
  end;

{ TXlsContractSheet }

constructor TXlsContractSheet.Create(AXls: TXlsFile);
var
  LCol: Integer;
  LRow: Integer;
  LValue: TCellValue;
begin
  inherited Create;
  FColCount := AXls.ColCount;
  SetLength(FCells, AXls.RowCount);
  for LRow := 0 to High(FCells) do
  begin
    SetLength(FCells[LRow], FColCount);
    for LCol := 0 to FColCount - 1 do
    begin
      LValue := AXls.GetCellValue(LRow + 1, LCol + 1);
      if LValue.IsFormula then
        LValue := LValue.AsFormula.FormulaResult;
      FCells[LRow][LCol].IsNumber := LValue.IsNumber;
      if LValue.IsNumber then
        FCells[LRow][LCol].Number := LValue.AsNumber
      else if LValue.IsString then
        FCells[LRow][LCol].Text := string(LValue.ToString);
    end;
  end;
end;

function TXlsContractSheet.ColCount: Integer;
begin
  Result := FColCount;
end;

function TXlsContractSheet.RowCount: Integer;
begin
  Result := Length(FCells);
end;

function TXlsContractSheet.Contains(ARow: Integer; ACol: Integer): Boolean;
begin
  Result := (ARow >= 1) and (ARow <= Length(FCells)) and (ACol >= 1) and (ACol <= FColCount);
end;

function TXlsContractSheet.Text(ARow: Integer; ACol: Integer): string;
begin
  Result := '';
  if Contains(ARow, ACol) then
    Result := FCells[ARow - 1][ACol - 1].Text;
end;

function TXlsContractSheet.TryNumber(ARow: Integer; ACol: Integer; out AValue: Double): Boolean;
begin
  AValue := 0;
  Result := Contains(ARow, ACol) and FCells[ARow - 1][ACol - 1].IsNumber;
  if Result then
    AValue := FCells[ARow - 1][ACol - 1].Number;
end;

{ TContractFileXls }

class function TContractFileXls.TryRead(const AFileName: string; out AFile: TContractFile;
  out ASheets: string): Boolean;
var
  LCells: IContractSheet;
  LIndex: Integer;
  LReader: TContractFileReader;
  LSheet: Integer;
  LXls: TXlsFile;
begin
  AFile   := Default(TContractFile);
  ASheets := '';
  LXls    := TXlsFile.Create(True);
  try
    LXls.Open(AFileName);
    for LIndex := 1 to LXls.SheetCount do
    begin
      if ASheets <> '' then
        ASheets := ASheets + ', ';
      ASheets := ASheets + LXls.GetSheetName(LIndex);
    end;
    LSheet := LXls.GetSheetIndex(C_FILE_SHEET, False);
    Result := LSheet > 0;
    if Result then
    begin
      LXls.ActiveSheet := LSheet;
      LCells  := TXlsContractSheet.Create(LXls);
      LReader := TContractFileReader.Create(LCells);
      try
        AFile := LReader.Read;
      finally
        LReader.Free;
      end;
    end;
  finally
    LXls.Free;
  end;
end;

end.
