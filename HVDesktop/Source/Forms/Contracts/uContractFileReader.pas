unit uContractFileReader;

interface

type
  /// Kontrat dosyasının sayfası. Satır ve kolonlar 1'den başlar. Formüllü hücrede kaydedilmiş sonuç okunur.
  IContractSheet = interface
    ['{5C0B1C5E-7F0D-4C39-9B8E-0D6A5E2F4A11}']
    function ColCount: Integer;
    function RowCount: Integer;
    /// Metin hücresinin metni; sayı ve boş hücrede boştur.
    function Text(ARow: Integer; ACol: Integer): string;
    /// Sayı ve tarih hücresinin değeri; diğerlerinde False.
    function TryNumber(ARow: Integer; ACol: Integer; out AValue: Double): Boolean;
  end;

  TContractFileRange = record
    DateFrom: TDateTime;
    DateTo: TDateTime;
  end;

  TContractFilePeriod = record
    Code: string;
    ReleaseDays: Integer;
    /// Dönemin tarih aralıkları; ilk aralık ana dönemdir.
    Ranges: TArray<TContractFileRange>;
  end;

  TContractFileRoom = record
    Code: string;
    /// Fiyatı bu odadan türetilmiştir; oda kendisiyse ya da dosyada yoksa boştur.
    BaseCode: string;
    Details: string;
    BoardCode: string;
    MinPax: string;
    MaxPax: string;
    Allotment: Integer;
    /// Dönem sırasıyla fiyatlar; 0 fiyat yok demektir.
    Rates: TArray<Double>;
  end;

  TContractFilePaxKind = (pkReduction, pkRate);

  /// İlave kişi ya da çocuk satırı. pkReduction'da değer orandır (0.3 = %30), pkRate'te tutardır.
  TContractFilePax = record
    Details: string;
    Kind: TContractFilePaxKind;
    /// Yaş aralığı yoksa ikisi de 0'dır.
    AgeFrom: Double;
    AgeTo: Double;
    Amounts: TArray<Double>;
  end;

  TContractFileActionKind = (akEarlyBooking, akLongStay, akOther);

  /// akOther aktarılmaz, yalnızca metniyle gösterilir.
  TContractFileAction = record
    Kind: TContractFileActionKind;
    Percent: Double;
    SalesTo: TDateTime;
    PaymentPercent: Double;
    PaymentDate: TDateTime;
    Nights: Integer;
    Details: string;
  end;

  TContractFileIssueKind = (
    ikNoHeading, ikNoDates, ikNoRooms, ikNoPeriods, ikNoRate, ikDuplicateRoom, ikReversedDates, ikPeriodGap,
    ikPeriodOverlap, ikPeriodOutside, ikAllotmentTotal, ikBaseRate, ikNotImported);

  TContractFileIssue = record
    Kind: TContractFileIssueKind;
    Details: string;
  end;

  TContractFile = record
    HotelName: string;
    HotelCode: string;
    GiataCode: string;
    AgencyName: string;
    SeasonName: string;
    SeasonYear: Integer;
    DateFrom: TDateTime;
    DateTo: TDateTime;
    CurrencyName: string;
    PriceType: string;
    PaymentNote: string;
    /// Bebek yaşının üst sınırı; dosyada yoksa 0'dır.
    InfantAge: Double;
    /// Dosyada yazan toplam kontenjan
    TotalAllotment: Integer;
    SignedAt: TDateTime;
    Periods: TArray<TContractFilePeriod>;
    Rooms: TArray<TContractFileRoom>;
    PaxRows: TArray<TContractFilePax>;
    Actions: TArray<TContractFileAction>;
    Notes: TArray<string>;
    Issues: TArray<TContractFileIssue>;
  end;

  /// Otelden gelen kontrat dosyasını okur ve denetler; hiçbir şey kaydetmez. Bölümler uContractFileLayout'taki başlık
  /// metinleriyle bulunur. Bulunamayan başlık ve tutarsız değerler Issues'a yazılır, okuma yarıda kesilmez.
  TContractFileReader = class
  strict private
    FFile: TContractFile;
    FSheet: IContractSheet;
    FHeadRow: Integer;            // oda ve dönem başlıklarının satırı
    FEndRow: Integer;             // toplam kontenjan satırı
    FCodeCol: Integer;
    FPeriodCols: TArray<Integer>;
    procedure AddAction(ARow: Integer; ACol: Integer; AToCol: Integer; AKind: TContractFileActionKind);
    procedure AddIssue(AKind: TContractFileIssueKind; const ADetails: string);
    procedure AddPax(ARow: Integer; const ADetails: string; AAgeFrom: Double; AAgeTo: Double);
    procedure CheckBaseRates;
    procedure CheckPeriods;
    procedure CheckRooms;
    function CellText(ARow: Integer; ACol: Integer): string;
    /// Metin AText ile mi başlıyor (büyük/küçük harf ve boşluk farkı gözetilmez)?
    function CellIs(ARow: Integer; ACol: Integer; const AText: string): Boolean;
    function ColInRow(ARow: Integer; AFromCol: Integer; const AText: string): Integer;
    function FindCell(const AText: string; AFromRow: Integer; out ARow: Integer; out ACol: Integer): Boolean;
    function NextNumber(ARow: Integer; AFromCol: Integer; AToCol: Integer; out ACol: Integer;
      out AValue: Double): Boolean;
    function NextText(ARow: Integer; AFromCol: Integer): string;
    function PeriodText(AIndex: Integer): string;
    procedure ReadActions;
    procedure ReadHeader;
    procedure ReadNotes;
    procedure ReadPaxRows;
    procedure ReadPeriods;
    procedure ReadPriceType;
    procedure ReadRooms;
    procedure ReadSignature;
    function RequireCell(const AText: string; out ARow: Integer; out ACol: Integer): Boolean;
    function RowText(ARow: Integer; AFromCol: Integer; AToCol: Integer): string;
    function TryAmount(ARow: Integer; ACol: Integer; out AValue: Double): Boolean;
  public
    constructor Create(const ASheet: IContractSheet);
    function Read: TContractFile;
  end;

/// Dosyadaki sayı metni: gereksiz sıfırlar yazılmaz ("131.25", "98").
function ContractNumberText(AValue: Double): string;

implementation

uses
  System.SysUtils,
  System.Math,
  uContractFileLayout;

const
  C_FIRST_COL        = 1;
  C_FIRST_ROW        = 1;
  C_NOT_FOUND        = 0;
  C_NO_VALUE         = 0;
  C_PERCENT          = 100;
  C_MIN_DATE         = 36526;    // 01.01.2000; bundan küçük sayı tarih değildir
  C_HEADER_ROWS      = 3;        // C_FILE_DURATION'ın altındaki satırlar
  C_SIGN_ROWS        = 3;        // imza tarihi başlığın en çok bu kadar üstündedir
  C_ROUND_DIGITS     = -3;
  C_RATE_TOLERANCE   = 0.011;
  C_RATIO_TOLERANCE  = 0.0005;
  C_NOTE_SEPARATOR   = ' ';
  C_FORMAT_NUMBER    = '0.###';
  C_FORMAT_DATE      = 'yyyy-mm-dd';

function ContractNumberText(AValue: Double): string;
var
  LFormat: TFormatSettings;
begin
  LFormat                  := FormatSettings;
  LFormat.DecimalSeparator := '.';
  Result                   := FormatFloat(C_FORMAT_NUMBER, AValue, LFormat);
end;

// Satır sonları ve ardışık boşluklar tek boşluk olur; bölünmez boşluk da boşluktur.
function CleanText(const AText: string): string;
var
  LChar: Char;
  LIndex: Integer;
begin
  Result := '';
  for LIndex := 1 to Length(AText) do
  begin
    LChar := AText[LIndex];
    if (LChar < ' ') or (LChar = #160) then
      LChar := ' ';
    if (LChar <> ' ') or ((Result <> '') and (Result[Length(Result)] <> ' ')) then
      Result := Result + LChar;
  end;
  Result := Trim(Result);
end;

function StartsWith(const AText: string; const APrefix: string): Boolean;
begin
  Result := Copy(LowerCase(CleanText(AText)), 1, Length(APrefix)) = APrefix;
end;

function StartsWithAny(const AText: string; const APrefixes: array of string): Boolean;
var
  LIndex: Integer;
begin
  Result := False;
  for LIndex := Low(APrefixes) to High(APrefixes) do
    Result := Result or StartsWith(AText, APrefixes[LIndex]);
end;

{ TContractFileReader }

constructor TContractFileReader.Create(const ASheet: IContractSheet);
begin
  inherited Create;
  FSheet := ASheet;
end;

function TContractFileReader.Read: TContractFile;
begin
  FFile := Default(TContractFile);
  ReadHeader;
  ReadPriceType;
  ReadPeriods;
  ReadRooms;
  if (FHeadRow > C_NOT_FOUND) and (FEndRow > C_NOT_FOUND) then
  begin
    ReadPaxRows;
    ReadActions;
    ReadNotes;
  end;
  ReadSignature;
  CheckPeriods;
  CheckRooms;
  CheckBaseRates;
  Result := FFile;
end;

procedure TContractFileReader.AddIssue(AKind: TContractFileIssueKind; const ADetails: string);
var
  LIssue: TContractFileIssue;
begin
  LIssue.Kind    := AKind;
  LIssue.Details := ADetails;
  SetLength(FFile.Issues, Length(FFile.Issues) + 1);
  FFile.Issues[High(FFile.Issues)] := LIssue;
end;

function TContractFileReader.CellText(ARow: Integer; ACol: Integer): string;
var
  LValue: Double;
begin
  if FSheet.TryNumber(ARow, ACol, LValue) then
    Result := ContractNumberText(LValue)
  else
    Result := CleanText(FSheet.Text(ARow, ACol));
end;

function TContractFileReader.CellIs(ARow: Integer; ACol: Integer; const AText: string): Boolean;
begin
  Result := StartsWith(FSheet.Text(ARow, ACol), AText);
end;

function TContractFileReader.ColInRow(ARow: Integer; AFromCol: Integer; const AText: string): Integer;
var
  LCol: Integer;
begin
  Result := C_NOT_FOUND;
  LCol   := AFromCol;
  while (Result = C_NOT_FOUND) and (LCol <= FSheet.ColCount) do
  begin
    if CellIs(ARow, LCol, AText) then
      Result := LCol;
    Inc(LCol);
  end;
end;

function TContractFileReader.FindCell(const AText: string; AFromRow: Integer; out ARow: Integer;
  out ACol: Integer): Boolean;
var
  LRow: Integer;
begin
  ARow := C_NOT_FOUND;
  ACol := C_NOT_FOUND;
  LRow := AFromRow;
  while (ACol = C_NOT_FOUND) and (LRow <= FSheet.RowCount) do
  begin
    ACol := ColInRow(LRow, C_FIRST_COL, AText);
    if ACol <> C_NOT_FOUND then
      ARow := LRow;
    Inc(LRow);
  end;
  Result := ACol <> C_NOT_FOUND;
end;

function TContractFileReader.RequireCell(const AText: string; out ARow: Integer; out ACol: Integer): Boolean;
begin
  Result := FindCell(AText, C_FIRST_ROW, ARow, ACol);
  if not Result then
    AddIssue(ikNoHeading, AText);
end;

function TContractFileReader.NextNumber(ARow: Integer; AFromCol: Integer; AToCol: Integer; out ACol: Integer;
  out AValue: Double): Boolean;
var
  LCol: Integer;
begin
  Result := False;
  ACol   := C_NOT_FOUND;
  AValue := C_NO_VALUE;
  LCol   := AFromCol;
  while (not Result) and (LCol <= AToCol) do
  begin
    Result := FSheet.TryNumber(ARow, LCol, AValue);
    if Result then
      ACol := LCol;
    Inc(LCol);
  end;
end;

function TContractFileReader.NextText(ARow: Integer; AFromCol: Integer): string;
var
  LCol: Integer;
begin
  Result := '';
  LCol   := AFromCol;
  while (Result = '') and (LCol <= FSheet.ColCount) do
  begin
    Result := CellText(ARow, LCol);
    Inc(LCol);
  end;
end;

function TContractFileReader.RowText(ARow: Integer; AFromCol: Integer; AToCol: Integer): string;
var
  LCol: Integer;
  LText: string;
  LValue: Double;
begin
  Result := '';
  for LCol := AFromCol to AToCol do
  begin
    LText := CellText(ARow, LCol);
    if FSheet.TryNumber(ARow, LCol, LValue) and (LValue >= C_MIN_DATE) then
      LText := FormatDateTime(C_FORMAT_DATE, LValue);
    if LText <> '' then
    begin
      if Result <> '' then
        Result := Result + C_NOTE_SEPARATOR;
      Result := Result + LText;
    end;
  end;
end;

// Oran hücresi sayı (0.3) ya da metin ("100%") olabilir.
function TContractFileReader.TryAmount(ARow: Integer; ACol: Integer; out AValue: Double): Boolean;
var
  LNumber: Integer;
  LText: string;
begin
  Result := FSheet.TryNumber(ARow, ACol, AValue);
  if not Result then
  begin
    LText := CleanText(FSheet.Text(ARow, ACol));
    if (LText <> '') and (LText[Length(LText)] = '%') and
      TryStrToInt(Trim(Copy(LText, 1, Length(LText) - 1)), LNumber) then
    begin
      AValue := LNumber / C_PERCENT;
      Result := True;
    end;
  end;
end;

function TContractFileReader.PeriodText(AIndex: Integer): string;
begin
  Result := FFile.Periods[AIndex].Code;
end;

procedure TContractFileReader.ReadHeader;
var
  LCol: Integer;
  LNumberCol: Integer;
  LRow: Integer;
  LRowIndex: Integer;
  LText: string;
  LValue: Double;
begin
  if RequireCell(C_FILE_HOTEL, LRow, LCol) then
    FFile.HotelName := NextText(LRow, LCol + 1);
  if RequireCell(C_FILE_HOTEL_CODE, LRow, LCol) then
  begin
    LText := NextText(LRow, LCol + 1);
    if NextNumber(LRow, LCol + 1, FSheet.ColCount, LNumberCol, LValue) then
      LText := LText + ContractNumberText(LValue);
    FFile.HotelCode := LText;
  end;
  if FindCell(C_FILE_GIATA_CODE, C_FIRST_ROW, LRow, LCol) then
    FFile.GiataCode := NextText(LRow, LCol + 1);
  if FindCell(C_FILE_PARTIES, C_FIRST_ROW, LRow, LCol) then
    FFile.AgencyName := CellText(LRow + 1, LCol);
  if RequireCell(C_FILE_DURATION, LRow, LCol) then
  begin
    for LRowIndex := LRow + 1 to LRow + C_HEADER_ROWS do
    begin
      if CellIs(LRowIndex, LCol, C_FILE_SEASON) then
      begin
        FFile.SeasonName := NextText(LRowIndex, LCol + 1);
        LNumberCol       := ColInRow(LRowIndex, LCol + 1, C_FILE_YEAR);
        if (LNumberCol <> C_NOT_FOUND) and NextNumber(LRowIndex, LNumberCol, FSheet.ColCount, LNumberCol, LValue) then
          FFile.SeasonYear := Trunc(LValue);
      end;
      if CellIs(LRowIndex, LCol, C_FILE_DATE_FROM) then
      begin
        if NextNumber(LRowIndex, LCol + 1, FSheet.ColCount, LNumberCol, LValue) and (LValue >= C_MIN_DATE) then
        begin
          FFile.DateFrom := Trunc(LValue);
          if NextNumber(LRowIndex, LNumberCol + 1, FSheet.ColCount, LNumberCol, LValue) and (LValue >= C_MIN_DATE) then
            FFile.DateTo := Trunc(LValue);
        end;
      end;
    end;
  end;
  if (FFile.DateFrom = C_NO_VALUE) or (FFile.DateTo = C_NO_VALUE) then
    AddIssue(ikNoDates, '');
  if RequireCell(C_FILE_CURRENCY, LRow, LCol) then
  begin
    LText := CellText(LRow, LCol);
    while Pos(' ', LText) > 0 do
      Delete(LText, 1, Pos(' ', LText));
    FFile.CurrencyName := LText;
  end;
end;

// İşaret (X) seçeneğin satırında, metnin sağındadır. Aynı bölümde ödeme notu da vardır.
procedure TContractFileReader.ReadPriceType;
var
  LCol: Integer;
  LLimit: Integer;
  LMarkCol: Integer;
  LRow: Integer;
  LText: string;
begin
  if not RequireCell(C_FILE_PRICE_TYPE, LRow, LCol) then
    Exit;
  LLimit := LRow + C_HEADER_ROWS - 1;
  while LRow <= LLimit do
  begin
    for LMarkCol := LCol + 1 to FSheet.ColCount do
    begin
      LText := CellText(LRow, LMarkCol);
      if (FFile.PriceType = '') and SameText(LText, C_FILE_MARK) then
        FFile.PriceType := CellText(LRow, LCol);
      if Pos(C_FILE_PAYMENT_TEXT, LowerCase(LText)) > 0 then
        FFile.PaymentNote := LText;
    end;
    Inc(LRow);
  end;
  if FFile.PriceType = '' then
    AddIssue(ikNoHeading, C_FILE_PRICE_TYPE + ' [X]');
end;

procedure TContractFileReader.ReadPeriods;
var
  LCol: Integer;
  LFrom: Double;
  LPeriod: TContractFilePeriod;
  LRange: TContractFileRange;
  LReleaseRow: Integer;
  LRow: Integer;
  LTitle: string;
  LTo: Double;
  LToCol: Integer;
  LValue: Double;
begin
  if not RequireCell(C_FILE_ROOM_CODE, FHeadRow, FCodeCol) then
    Exit;
  if not FindCell(C_FILE_RELEASE, FHeadRow, LReleaseRow, LCol) then
  begin
    AddIssue(ikNoHeading, C_FILE_RELEASE);
    Exit;
  end;
  LCol := ColInRow(FHeadRow, FCodeCol + 1, C_FILE_PERIOD);
  while LCol <> C_NOT_FOUND do
  begin
    LTitle         := CellText(FHeadRow, LCol);
    LPeriod        := Default(TContractFilePeriod);
    LPeriod.Code   := Copy(LTitle, Length(C_FILE_PERIOD) + 1, Length(LTitle));
    LToCol         := ColInRow(FHeadRow + 1, LCol + 1, C_FILE_DATE_TO);
    for LRow := FHeadRow + 2 to LReleaseRow - 2 do
    begin
      if FSheet.TryNumber(LRow, LCol, LFrom) and (LFrom >= C_MIN_DATE) and (LToCol <> C_NOT_FOUND) then
      begin
        LRange.DateFrom := Trunc(LFrom);
        LRange.DateTo   := LRange.DateFrom;
        if FSheet.TryNumber(LRow, LToCol, LTo) then
          LRange.DateTo := Trunc(LTo);
        SetLength(LPeriod.Ranges, Length(LPeriod.Ranges) + 1);
        LPeriod.Ranges[High(LPeriod.Ranges)] := LRange;
      end;
    end;
    if FSheet.TryNumber(LReleaseRow - 1, LCol, LValue) then
      LPeriod.ReleaseDays := Trunc(LValue);
    // Tarihi olmayan dönem kullanılmamıştır.
    if Length(LPeriod.Ranges) > 0 then
    begin
      SetLength(FFile.Periods, Length(FFile.Periods) + 1);
      FFile.Periods[High(FFile.Periods)] := LPeriod;
      SetLength(FPeriodCols, Length(FPeriodCols) + 1);
      FPeriodCols[High(FPeriodCols)] := LCol;
    end;
    LCol := ColInRow(FHeadRow, LCol + 1, C_FILE_PERIOD);
  end;
  if Length(FFile.Periods) = 0 then
    AddIssue(ikNoPeriods, '');
end;

procedure TContractFileReader.ReadRooms;
var
  LAllotmentCol: Integer;
  LBaseCol: Integer;
  LBoardCol: Integer;
  LCol: Integer;
  LIndex: Integer;
  LMaxCol: Integer;
  LMinCol: Integer;
  LRoom: TContractFileRoom;
  LRow: Integer;
  LValue: Double;
begin
  if (FHeadRow = C_NOT_FOUND) or (Length(FPeriodCols) = 0) then
    Exit;
  if not FindCell(C_FILE_ROOMS_END, FHeadRow, FEndRow, LCol) then
  begin
    AddIssue(ikNoHeading, C_FILE_ROOMS_END);
    Exit;
  end;
  if NextNumber(FEndRow, LCol + 1, FPeriodCols[0] - 1, LIndex, LValue) then
    FFile.TotalAllotment := Trunc(LValue);
  LAllotmentCol := ColInRow(FHeadRow, C_FIRST_COL, C_FILE_ALLOTMENT);
  LMinCol       := ColInRow(FHeadRow, FCodeCol, C_FILE_MIN_PAX);
  LMaxCol       := ColInRow(FHeadRow, FCodeCol, C_FILE_MAX_PAX);
  LBoardCol     := ColInRow(FHeadRow, FCodeCol, C_FILE_BOARD);
  if (LAllotmentCol = C_NOT_FOUND) or (LMinCol = C_NOT_FOUND) or (LMaxCol = C_NOT_FOUND) or
    (LBoardCol = C_NOT_FOUND) then
  begin
    AddIssue(ikNoHeading, C_FILE_ALLOTMENT + ', ' + C_FILE_MIN_PAX + ', ' + C_FILE_MAX_PAX + ', ' + C_FILE_BOARD);
    Exit;
  end;
  for LRow := FHeadRow + 1 to FEndRow - 1 do
  begin
    // Fiyatı ya da kontenjanı olmayan satır oda değildir (oda açıklaması kodun altındaki satırdadır).
    if (CleanText(FSheet.Text(LRow, FCodeCol)) <> '') and
      (FSheet.TryNumber(LRow, FPeriodCols[0], LValue) or FSheet.TryNumber(LRow, LAllotmentCol, LValue)) then
    begin
      LRoom           := Default(TContractFileRoom);
      LRoom.Code      := CellText(LRow, FCodeCol);
      LRoom.MinPax    := CellText(LRow, LMinCol);
      LRoom.MaxPax    := CellText(LRow, LMaxCol);
      LRoom.BoardCode := CellText(LRow, LBoardCol);
      LRoom.Details   := RowText(LRow + 1, FCodeCol + 1, FPeriodCols[0] - 1);
      if FSheet.TryNumber(LRow, LAllotmentCol, LValue) then
        LRoom.Allotment := Trunc(LValue);
      SetLength(LRoom.Rates, Length(FPeriodCols));
      for LIndex := 0 to High(FPeriodCols) do
      begin
        if FSheet.TryNumber(LRow, FPeriodCols[LIndex], LValue) then
          LRoom.Rates[LIndex] := RoundTo(LValue, C_ROUND_DIGITS);
      end;
      // Dönemlerin sağındaki hesap bölümü oda kodu ve fiyatın türetildiği odanın koduyla başlar.
      LBaseCol := FPeriodCols[High(FPeriodCols)] + 1;
      while (LBaseCol < FSheet.ColCount) and (CellText(LRow, LBaseCol) <> LRoom.Code) do
        Inc(LBaseCol);
      if (LBaseCol < FSheet.ColCount) and (CellText(LRow, LBaseCol + 1) <> LRoom.Code) then
        LRoom.BaseCode := CellText(LRow, LBaseCol + 1);
      SetLength(FFile.Rooms, Length(FFile.Rooms) + 1);
      FFile.Rooms[High(FFile.Rooms)] := LRoom;
    end;
  end;
  if Length(FFile.Rooms) = 0 then
    AddIssue(ikNoRooms, '');
end;

procedure TContractFileReader.AddPax(ARow: Integer; const ADetails: string; AAgeFrom: Double; AAgeTo: Double);
var
  LFound: Boolean;
  LIndex: Integer;
  LMarkCol: Integer;
  LPax: TContractFilePax;
  LRateCol: Integer;
  LReductionCol: Integer;
  LValue: Double;
begin
  LPax         := Default(TContractFilePax);
  LPax.Details := ADetails;
  LPax.AgeFrom := AAgeFrom;
  LPax.AgeTo   := AAgeTo;
  LReductionCol := ColInRow(ARow, C_FIRST_COL, C_FILE_REDUCTION);
  LRateCol      := ColInRow(ARow, LReductionCol + 1, C_FILE_RATE);
  // İşaret seçeneğin solundadır; "rate" işaretliyse ya da satır seçeneksizse (ek ücret) değer tutardır.
  if LReductionCol = C_NOT_FOUND then
    LPax.Kind := pkRate
  else if LRateCol <> C_NOT_FOUND then
  begin
    for LMarkCol := LReductionCol + 1 to LRateCol - 1 do
    begin
      if SameText(CellText(ARow, LMarkCol), C_FILE_MARK) then
        LPax.Kind := pkRate;
    end;
  end;
  SetLength(LPax.Amounts, Length(FPeriodCols));
  LFound := False;
  for LIndex := 0 to High(FPeriodCols) do
  begin
    if TryAmount(ARow, FPeriodCols[LIndex], LValue) then
    begin
      LPax.Amounts[LIndex] := LValue;
      LFound               := True;
    end;
  end;
  // "At all periods" satırında tek değer yazılıdır.
  if ColInRow(ARow, FPeriodCols[0] + 1, C_FILE_ALL_PERIODS) <> C_NOT_FOUND then
  begin
    for LIndex := 1 to High(LPax.Amounts) do
      LPax.Amounts[LIndex] := LPax.Amounts[0];
  end;
  if LFound then
  begin
    SetLength(FFile.PaxRows, Length(FFile.PaxRows) + 1);
    FFile.PaxRows[High(FFile.PaxRows)] := LPax;
  end;
end;

procedure TContractFileReader.ReadPaxRows;
var
  LAgeCol: Integer;
  LAgeFrom: Double;
  LAgeTo: Double;
  LChildRow: Integer;
  LCol: Integer;
  LLastRow: Integer;
  LNumberCol: Integer;
  LRow: Integer;
  LTitle: string;
  LToCol: Integer;
begin
  if not FindCell(C_FILE_EARLY_BOOKING, FEndRow, LLastRow, LCol) then
  begin
    AddIssue(ikNoHeading, C_FILE_EARLY_BOOKING);
    Exit;
  end;
  if not FindCell(C_FILE_CHILD_ROWS, FEndRow, LChildRow, LCol) then
  begin
    AddIssue(ikNoHeading, C_FILE_CHILD_ROWS);
    Exit;
  end;
  // İlave kişi satırlarının adı, solda bebek yaşı bölümü olduğu için oda açıklamasıyla aynı kolondadır.
  for LRow := FEndRow to LChildRow - 1 do
  begin
    LAgeCol := ColInRow(LRow, C_FIRST_COL, C_FILE_CHILD);
    if (LAgeCol <> C_NOT_FOUND) and (ColInRow(LRow, LAgeCol, C_FILE_YEARS) <> C_NOT_FOUND) and
      NextNumber(LRow, LAgeCol + 1, ColInRow(LRow, LAgeCol, C_FILE_YEARS), LNumberCol, LAgeTo) then
      FFile.InfantAge := LAgeTo;
    LToCol := ColInRow(LRow, C_FIRST_COL, C_FILE_YEARS) + 1;
    LTitle := '';
    LCol   := Max(LToCol, FCodeCol + 1);
    while (LTitle = '') and (LCol < FPeriodCols[0]) do
    begin
      LTitle := CleanText(FSheet.Text(LRow, LCol));
      if SameText(LTitle, C_FILE_MARK) then
        LTitle := '';
      Inc(LCol);
    end;
    AddPax(LRow, LTitle, C_NO_VALUE, C_NO_VALUE);
  end;
  LTitle := '';
  for LRow := LChildRow + 1 to LLastRow - 1 do
  begin
    LToCol  := ColInRow(LRow, C_FIRST_COL, C_FILE_DATE_TO);
    LAgeCol := ColInRow(LRow, C_FIRST_COL, C_FILE_YEARS);
    if (LToCol <> C_NOT_FOUND) and (LToCol < LAgeCol) and not StartsWithAny(CellText(LRow, C_FIRST_COL),
      C_FILE_OTHERS) then
    begin
      if CellText(LRow, C_FIRST_COL) <> '' then
        LTitle := CellText(LRow, C_FIRST_COL);
      if NextNumber(LRow, C_FIRST_COL, LToCol, LNumberCol, LAgeFrom) and
        NextNumber(LRow, LToCol, LAgeCol, LNumberCol, LAgeTo) then
        AddPax(LRow, LTitle, LAgeFrom, LAgeTo);
    end;
  end;
end;

procedure TContractFileReader.AddAction(ARow: Integer; ACol: Integer; AToCol: Integer;
  AKind: TContractFileActionKind);
var
  LAction: TContractFileAction;
  LCol: Integer;
  LFilled: Boolean;
  LValue: Double;
begin
  LAction         := Default(TContractFileAction);
  LAction.Kind    := AKind;
  LAction.Details := RowText(ARow, ACol, AToCol);
  LFilled         := False;
  for LCol := ACol + 1 to AToCol do
  begin
    if TryAmount(ARow, LCol, LValue) and (LValue <> C_NO_VALUE) then
    begin
      if LValue >= C_MIN_DATE then
      begin
        if LAction.SalesTo = C_NO_VALUE then
          LAction.SalesTo := Trunc(LValue)
        else if LAction.PaymentDate = C_NO_VALUE then
          LAction.PaymentDate := Trunc(LValue);
      end
      else if LAction.Percent = C_NO_VALUE then
        LAction.Percent := LValue
      else if (AKind = akLongStay) and (LAction.Nights = C_NO_VALUE) then
        LAction.Nights := Trunc(LValue)
      else if (AKind = akEarlyBooking) and (LAction.PaymentPercent = C_NO_VALUE) then
        LAction.PaymentPercent := LValue * C_PERCENT;
      LFilled := True;
    end;
  end;
  // Boş satırlar şablondan gelir. Erken rezervasyon indirimsiz yazılmaz.
  if (not LFilled) or ((AKind = akEarlyBooking) and (LAction.SalesTo = C_NO_VALUE)) then
    Exit;
  SetLength(FFile.Actions, Length(FFile.Actions) + 1);
  FFile.Actions[High(FFile.Actions)] := LAction;
  if AKind = akOther then
    AddIssue(ikNotImported, LAction.Details);
end;

// Bir satırda iki aksiyon yan yana olabilir (ör. Senior ve Long Stay).
procedure TContractFileReader.ReadActions;
var
  LCol: Integer;
  LCols: TArray<Integer>;
  LIndex: Integer;
  LKind: TContractFileActionKind;
  LRow: Integer;
  LSignCol: Integer;
  LSignRow: Integer;
  LText: string;
  LToCol: Integer;
begin
  if not FindCell(C_FILE_SIGNATURE, FEndRow, LSignRow, LSignCol) then
  begin
    AddIssue(ikNoHeading, C_FILE_SIGNATURE);
    LSignRow := FSheet.RowCount;
  end;
  for LRow := FEndRow + 1 to LSignRow - 1 do
  begin
    SetLength(LCols, 0);
    for LCol := C_FIRST_COL to FSheet.ColCount do
    begin
      LText := CleanText(FSheet.Text(LRow, LCol));
      if StartsWith(LText, C_FILE_EARLY_BOOKING) or StartsWith(LText, C_FILE_LONG_STAY) or
        StartsWithAny(LText, C_FILE_OTHERS) then
      begin
        SetLength(LCols, Length(LCols) + 1);
        LCols[High(LCols)] := LCol;
      end;
    end;
    for LIndex := 0 to High(LCols) do
    begin
      LToCol := FSheet.ColCount;
      if LIndex < High(LCols) then
        LToCol := LCols[LIndex + 1] - 1;
      LText := CleanText(FSheet.Text(LRow, LCols[LIndex]));
      LKind := akOther;
      if StartsWith(LText, C_FILE_EARLY_BOOKING) then
        LKind := akEarlyBooking
      else if StartsWith(LText, C_FILE_LONG_STAY) then
        LKind := akLongStay;
      AddAction(LRow, LCols[LIndex], LToCol, LKind);
    end;
  end;
end;

// Notlar son aksiyon satırından sonra başlar, indirim ve katkı satırlarında biter.
procedure TContractFileReader.ReadNotes;
var
  LCol: Integer;
  LDone: Boolean;
  LFirstRow: Integer;
  LRow: Integer;
  LText: string;
begin
  LFirstRow := C_NOT_FOUND;
  LRow      := FEndRow;
  while FindCell(C_FILE_EXPEDIENT, LRow, LFirstRow, LCol) do
    LRow := LFirstRow + 1;
  if LRow = FEndRow then
    Exit;
  LDone := False;
  while (not LDone) and (LRow <= FSheet.RowCount) do
  begin
    LText := RowText(LRow, C_FIRST_COL, FSheet.ColCount);
    LDone := StartsWithAny(LText, C_FILE_NOTES_END);
    if (not LDone) and (Trim(StringReplace(LText, '0', '', [rfReplaceAll])) <> '') then
    begin
      SetLength(FFile.Notes, Length(FFile.Notes) + 1);
      FFile.Notes[High(FFile.Notes)] := LText;
    end;
    Inc(LRow);
  end;
end;

procedure TContractFileReader.ReadSignature;
var
  LCol: Integer;
  LRow: Integer;
  LSignRow: Integer;
  LValue: Double;
begin
  if not FindCell(C_FILE_PLACE, C_FIRST_ROW, LSignRow, LCol) then
    Exit;
  LCol := ColInRow(LSignRow, LCol + 1, C_FILE_DATE);
  if LCol = C_NOT_FOUND then
    Exit;
  for LRow := Max(C_FIRST_ROW, LSignRow - C_SIGN_ROWS) to LSignRow - 1 do
  begin
    if FSheet.TryNumber(LRow, LCol, LValue) and (LValue >= C_MIN_DATE) then
      FFile.SignedAt := Trunc(LValue);
  end;
end;

// Kontratın her gecesi tam bir döneme düşmelidir. Kontrat dışına taşan aralık ayrıca yazılır.
procedure TContractFileReader.CheckPeriods;
var
  LCount: Integer;
  LDay: Integer;
  LFrom: Integer;
  LIndex: Integer;
  LKind: TContractFileIssueKind;
  LNames: string;
  LOpen: string;
  LOpenFrom: Integer;
  LOpenKind: TContractFileIssueKind;
  LRange: TContractFileRange;
  LState: string;
  LTo: Integer;
begin
  for LIndex := 0 to High(FFile.Periods) do
  begin
    for LRange in FFile.Periods[LIndex].Ranges do
    begin
      if LRange.DateFrom > LRange.DateTo then
        AddIssue(ikReversedDates, PeriodText(LIndex) + ': ' + FormatDateTime(C_FORMAT_DATE, LRange.DateFrom) +
          ' - ' + FormatDateTime(C_FORMAT_DATE, LRange.DateTo))
      else if (FFile.DateFrom > C_NO_VALUE) and (FFile.DateTo > C_NO_VALUE) and
        ((LRange.DateFrom < FFile.DateFrom) or (LRange.DateTo > FFile.DateTo)) then
        AddIssue(ikPeriodOutside, PeriodText(LIndex) + ': ' + FormatDateTime(C_FORMAT_DATE, LRange.DateFrom) +
          ' - ' + FormatDateTime(C_FORMAT_DATE, LRange.DateTo));
    end;
  end;
  if (FFile.DateFrom = C_NO_VALUE) or (FFile.DateTo < FFile.DateFrom) or (Length(FFile.Periods) = 0) then
    Exit;
  LFrom     := Trunc(FFile.DateFrom);
  LTo       := Trunc(FFile.DateTo);
  LOpen     := '';
  LOpenFrom := LFrom;
  LOpenKind := ikPeriodGap;
  // Son günden sonraki gün, açık kalan aralığı kapatır.
  for LDay := LFrom to LTo + 1 do
  begin
    LCount := 0;
    LNames := '';
    for LIndex := 0 to High(FFile.Periods) do
    begin
      for LRange in FFile.Periods[LIndex].Ranges do
      begin
        if (LRange.DateFrom <= LDay) and (LRange.DateTo >= LDay) then
        begin
          Inc(LCount);
          if LNames <> '' then
            LNames := LNames + ', ';
          LNames := LNames + PeriodText(LIndex);
        end;
      end;
    end;
    LKind  := ikPeriodGap;
    LState := '';
    if LDay <= LTo then
    begin
      if LCount = 0 then
        LState := '-'
      else if LCount > 1 then
      begin
        LKind  := ikPeriodOverlap;
        LState := LNames;
      end;
    end;
    if LState <> LOpen then
    begin
      if LOpen <> '' then
      begin
        LNames := FormatDateTime(C_FORMAT_DATE, LOpenFrom) + ' - ' + FormatDateTime(C_FORMAT_DATE, LDay - 1);
        if LOpenKind = ikPeriodOverlap then
          LNames := LOpen + ': ' + LNames;
        AddIssue(LOpenKind, LNames);
      end;
      LOpen     := LState;
      LOpenFrom := LDay;
      LOpenKind := LKind;
    end;
  end;
end;

procedure TContractFileReader.CheckRooms;
var
  LIndex: Integer;
  LOther: Integer;
  LPeriod: Integer;
  LSum: Integer;
  LText: string;
begin
  LSum := 0;
  for LIndex := 0 to High(FFile.Rooms) do
  begin
    Inc(LSum, FFile.Rooms[LIndex].Allotment);
    LText := '';
    for LPeriod := 0 to High(FFile.Rooms[LIndex].Rates) do
    begin
      if FFile.Rooms[LIndex].Rates[LPeriod] <= C_NO_VALUE then
        LText := LText + ' ' + PeriodText(LPeriod);
    end;
    if LText <> '' then
      AddIssue(ikNoRate, FFile.Rooms[LIndex].Code + ':' + LText);
    for LOther := 0 to LIndex - 1 do
    begin
      if SameText(FFile.Rooms[LOther].Code, FFile.Rooms[LIndex].Code) then
        AddIssue(ikDuplicateRoom, FFile.Rooms[LIndex].Code);
    end;
  end;
  if (FEndRow > C_NOT_FOUND) and (LSum <> FFile.TotalAllotment) then
    AddIssue(ikAllotmentTotal, Format('%d / %d', [LSum, FFile.TotalAllotment]));
end;

// Türetilmiş odanın baz odaya oranı ya da farkı dönemden döneme değişmez. Çoğunluktan ayrılan dönem büyük olasılıkla
// dosyada yanlış hücreye bağlanmış bir formüldür; fiyat yine dosyadaki gibi okunur.
procedure TContractFileReader.CheckBaseRates;
var
  LBase: Integer;
  LBaseRates: TArray<Double>;
  LBest: Integer;
  LBestText: string;
  LByRatio: Boolean;
  LCount: Integer;
  LIndex: Integer;
  LMatches: Boolean;
  LOther: Integer;
  LPeriod: Integer;
  LRates: TArray<Double>;
  LRef: Integer;
  LText: string;
begin
  for LIndex := 0 to High(FFile.Rooms) do
  begin
    LBase := -1;
    for LOther := 0 to High(FFile.Rooms) do
    begin
      if (FFile.Rooms[LIndex].BaseCode <> '') and
        SameText(FFile.Rooms[LOther].Code, FFile.Rooms[LIndex].BaseCode) then
        LBase := LOther;
    end;
    if LBase >= 0 then
    begin
      LRates     := FFile.Rooms[LIndex].Rates;
      LBaseRates := FFile.Rooms[LBase].Rates;
      LBest      := 0;
      LBestText  := '';
      for LByRatio := False to True do
      begin
        for LRef := 0 to High(LRates) do
        begin
          LCount := 0;
          LText  := '';
          for LPeriod := 0 to High(LRates) do
          begin
            if (LBaseRates[LRef] <= C_NO_VALUE) or (LBaseRates[LPeriod] <= C_NO_VALUE) then
              LMatches := False
            else if LByRatio then
              LMatches := Abs(LRates[LPeriod] / LBaseRates[LPeriod] - LRates[LRef] / LBaseRates[LRef]) <
                C_RATIO_TOLERANCE
            else
              LMatches := Abs((LRates[LPeriod] - LBaseRates[LPeriod]) - (LRates[LRef] - LBaseRates[LRef])) <
                C_RATE_TOLERANCE;
            if LMatches then
              Inc(LCount)
            else
              LText := LText + ' ' + PeriodText(LPeriod);
          end;
          if LCount > LBest then
          begin
            LBest     := LCount;
            LBestText := LText;
          end;
        end;
      end;
      if (LBestText <> '') and (LBest * 2 > Length(LRates)) then
        AddIssue(ikBaseRate, FFile.Rooms[LIndex].Code + ' (' + FFile.Rooms[LIndex].BaseCode + '):' + LBestText);
    end;
  end;
end;

end.
