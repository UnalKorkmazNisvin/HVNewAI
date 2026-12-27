unit fContractFile;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Grids,
  uContractFileReader,
  uRecordGrid;

type
  /// Otelden gelen kontrat dosyasının (Excel) önizlemesi: dosya okunur, denetlenir ve gösterilir. Hiçbir şey
  /// kaydedilmez.
  TfrmContractFile = class(TForm)
    pnlHeader: TPanel;
    lblFile: TLabel;
    btnOpen: TButton;
    pgcDetails: TPageControl;
    tabGeneral: TTabSheet;
    grdGeneral: TDrawGrid;
    tabRooms: TTabSheet;
    grdRooms: TDrawGrid;
    tabPeriods: TTabSheet;
    grdPeriods: TDrawGrid;
    tabPaxes: TTabSheet;
    grdPaxes: TDrawGrid;
    tabActions: TTabSheet;
    grdActions: TDrawGrid;
    tabNotes: TTabSheet;
    mmoNotes: TMemo;
    tabChecks: TTabSheet;
    grdChecks: TDrawGrid;
    pnlButtons: TPanel;
    lblInfo: TLabel;
    btnCancel: TButton;
    procedure btnOpenClick(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure pgcDetailsChange(Sender: TObject);
  strict private
    FActionGrid: TRecordGrid;
    FCheckGrid: TRecordGrid;
    FGeneralGrid: TRecordGrid;
    FPaxGrid: TRecordGrid;
    FPeriodGrid: TRecordGrid;
    FRoomGrid: TRecordGrid;
    function ChooseFile: Boolean;
    procedure ReadFile(const AFileName: string);
    procedure Setup;
    procedure ShowActions(const AFile: TContractFile);
    procedure ShowChecks(const AFile: TContractFile);
    procedure ShowFile(const AFile: TContractFile);
    procedure ShowGeneral(const AFile: TContractFile);
    procedure ShowPaxes(const AFile: TContractFile);
    procedure ShowPeriods(const AFile: TContractFile);
    procedure ShowRooms(const AFile: TContractFile);
    procedure SizeGrids;
  public
    destructor Destroy; override;
    class procedure Execute; static;
  end;

implementation

{$R *.dfm}

uses
  System.IOUtils,
  Vcl.Dialogs,
  uAppTheme,
  uContractFileXls,
  uLocalizer,
  uNavPane;

const
  C_FILTER             = 'Excel (*.xlsm;*.xlsx;*.xls)|*.xlsm;*.xlsx;*.xls';
  C_RANGE              = ' - ';
  C_NO_ID              = 0;
  C_PERCENT            = 100;
  C_ROOM_COLUMNS       = 7;       // dönemlerden önceki kolonlar
  C_PAX_COLUMNS        = 3;
  C_WIDTH_PRICE        = 80;
  C_WIDTH_LABEL        = 220;
  C_CAP_ACTION         = 11019;   // Action (Aksiyon)
  C_CAP_ACTIONS        = 14330;   // Actions (Aksiyonlar)
  C_CAP_AGE            = 13314;   // Age (Yaş)
  C_CAP_ALLOTMENT      = 10174;   // Allotment (Kontenjan)
  C_CAP_BASE_ROOM      = 10607;   // Base Room (Baz Oda)
  C_CAP_BOARD          = 10550;   // Board (Pansiyon)
  C_CAP_CODE           = 10615;   // Code (Kodu)
  C_CAP_CURRENCY       = 11890;   // Currency (Döviz)
  C_CAP_DATE_FROM      = 10747;   // Date From (Başlama Tarihi)
  C_CAP_DATE_TO        = 10748;   // Date To (Bitiş Tarihi)
  C_CAP_DAYS           = 15014;   // Days (Gün Sayı)
  C_CAP_DISCOUNT       = 15980;   // Discount % (İndirim %)
  C_CAP_GENERAL        = 10038;   // General (Genel)
  C_CAP_HOTEL          = 10740;   // Hotel (Otel)
  C_CAP_HOTEL_CODE     = 16353;   // Hotel Code (Otel Kodu)
  C_CAP_INFANT_AGE     = 10679;   // Age of Infant (Bebek Yaşı)
  C_CAP_NOTES          = 10243;   // Notes (Notlar)
  C_CAP_PAYMENT        = 12397;   // Payment (Ödeme)
  C_CAP_PAYMENT_DATE   = 12077;   // Payment Date (Ödeme Tarihi)
  C_CAP_PAYMENT_RATE   = 10939;   // Payment Rate (Ödeme Oranı)
  C_CAP_PRICING        = 12092;   // Pricing (Fiyatlandırma)
  C_CAP_RELEASE_DAYS   = 14382;   // Release Days (Opsiyon Günleri)
  C_CAP_ROOM           = 10691;   // Room (Oda)
  C_CAP_ROOMS          = 19238;   // Rooms (Odalar)
  C_CAP_SEASON         = 11934;   // Season (Sezon)
  C_CAP_SIGNED_DATE    = 22224;   // Signed Date (İmzalanma Tarihi)
  C_CAP_STAY           = 14415;   // Stay (Kal)

function DateText(ADate: TDateTime): string;
begin
  Result := '';
  if ADate > 0 then
    Result := DateToStr(ADate);
end;

// 0 "yok" demektir ve boş gösterilir.
function NumberText(AValue: Double): string;
begin
  Result := '';
  if AValue <> 0 then
    Result := ContractNumberText(AValue);
end;

function IssueText(AKind: TContractFileIssueKind): string;
begin
  case AKind of
    ikNoHeading:
      Result := TLocalizer.Text('Contracts.FileNoHeading', 'Heading not found in the file');
    ikNoDates:
      Result := TLocalizer.Text('Contracts.FileNoDates', 'The contract dates could not be read');
    ikNoRooms:
      Result := TLocalizer.Text('Contracts.FileNoRooms', 'No room was found');
    ikNoPeriods:
      Result := TLocalizer.Text('Contracts.FileNoPeriods', 'No period was found');
    ikNoRate:
      Result := TLocalizer.Text('Contracts.FileNoRate', 'Period without price');
    ikDuplicateRoom:
      Result := TLocalizer.Text('Contracts.FileDuplicateRoom', 'Room code used more than once');
    ikReversedDates:
      Result := TLocalizer.Text('Contracts.DatesReversed', 'The start date cannot be after the end date.');
    ikPeriodGap:
      Result := TLocalizer.Text('Contracts.FilePeriodGap', 'Dates without a period');
    ikPeriodOverlap:
      Result := TLocalizer.Text('Contracts.FilePeriodOverlap', 'Dates in more than one period');
    ikPeriodOutside:
      Result := TLocalizer.Text('Contracts.FilePeriodOutside', 'Period outside the contract dates');
    ikAllotmentTotal:
      Result := TLocalizer.Text('Contracts.FileAllotmentTotal', 'Room allotments differ from the total in the file');
    ikBaseRate:
      Result := TLocalizer.Text('Contracts.FileBaseRate', 'Price does not follow the base room as in other periods');
  else
    Result := TLocalizer.Text('Contracts.FileNotImported', 'Read as text only, enter by hand');
  end;
end;

{ TfrmContractFile }

class procedure TfrmContractFile.Execute;
var
  LForm: TfrmContractFile;
begin
  LForm := TfrmContractFile.Create(Application);
  try
    LForm.Setup;
    if LForm.ChooseFile then
      LForm.ShowModal;
  finally
    LForm.Free;
  end;
end;

destructor TfrmContractFile.Destroy;
begin
  OnResize := nil;
  inherited;
end;

procedure TfrmContractFile.Setup;
var
  LCheck: string;
  LDetails: string;
  LField: string;
begin
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlHeader, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlButtons, C_NAV_COLOR_CONTENT);
  LCheck              := TLocalizer.Text('Contracts.FileCheck', 'Check');
  LDetails            := TLocalizer.Text('Contracts.FileDetails', 'Details');
  LField              := TLocalizer.Text('Contracts.FileField', 'Field');
  Caption             := TLocalizer.Text('Contracts.FilePreview', 'Contract File Preview');
  btnOpen.Caption     := TLocalizer.Text('Contracts.FileOpen', 'Open Another File');
  tabGeneral.Caption  := TLocalizer.Caption(C_CAP_GENERAL, 'General');
  tabRooms.Caption    := TLocalizer.Caption(C_CAP_ROOMS, 'Rooms');
  tabPeriods.Caption  := TLocalizer.Text('Contracts.FilePeriods', 'Periods');
  tabPaxes.Caption    := TLocalizer.Text('Contracts.FilePaxes', 'Extra Persons and Children');
  tabActions.Caption  := TLocalizer.Caption(C_CAP_ACTIONS, 'Actions');
  tabNotes.Caption    := TLocalizer.Caption(C_CAP_NOTES, 'Notes');
  lblInfo.Font.Color  := C_NAV_COLOR_SUBTLE;
  FGeneralGrid := TRecordGrid.CreateFor(grdGeneral, [LField, LDetails], [C_WIDTH_LABEL, 0], []);
  FRoomGrid    := TRecordGrid.CreateFor(grdRooms, [LField, LDetails], [C_WIDTH_LABEL, 0], []);
  FPeriodGrid  := TRecordGrid.CreateFor(grdPeriods, [TLocalizer.Caption(C_CAP_CODE, 'Code'),
    TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'),
    TLocalizer.Caption(C_CAP_DAYS, 'Days'), TLocalizer.Caption(C_CAP_RELEASE_DAYS, 'Release Days')],
    [0, 140, 140, 100, 140], [3, 4]);
  FPaxGrid     := TRecordGrid.CreateFor(grdPaxes, [LField, LDetails], [C_WIDTH_LABEL, 0], []);
  FActionGrid  := TRecordGrid.CreateFor(grdActions, [TLocalizer.Caption(C_CAP_ACTION, 'Action'),
    TLocalizer.Caption(C_CAP_DISCOUNT, 'Discount %'), TLocalizer.Text('Contracts.FileSalesTo', 'Sales Until'),
    TLocalizer.Caption(C_CAP_STAY, 'Stay'), TLocalizer.Caption(C_CAP_PAYMENT_RATE, 'Payment Rate'),
    TLocalizer.Caption(C_CAP_PAYMENT_DATE, 'Payment Date'), LDetails], [150, 90, 110, 70, 110, 120, 0], [1, 3, 4]);
  FCheckGrid   := TRecordGrid.CreateFor(grdChecks, [LCheck, LDetails], [420, 0], []);
  pgcDetails.ActivePage := tabGeneral;
end;

procedure TfrmContractFile.btnOpenClick(Sender: TObject);
begin
  ChooseFile;
end;

function TfrmContractFile.ChooseFile: Boolean;
var
  LDialog: TOpenDialog;
begin
  LDialog := TOpenDialog.Create(nil);
  try
    LDialog.Filter  := C_FILTER;
    LDialog.Options := LDialog.Options + [ofFileMustExist];
    Result          := LDialog.Execute;
    if Result then
      ReadFile(LDialog.FileName);
  finally
    LDialog.Free;
  end;
end;

procedure TfrmContractFile.ReadFile(const AFileName: string);
var
  LError: string;
  LFile: TContractFile;
  LSheets: string;
begin
  LError        := '';
  LFile         := Default(TContractFile);
  Screen.Cursor := crHourGlass;
  try
    try
      if not TContractFileXls.TryRead(AFileName, LFile, LSheets) then
        LError := TLocalizer.Text('Contracts.FileNoSheet', 'The file has no known contract sheet. Its sheets:') + ' ' +
          LSheets;
    except
      on E: Exception do
        LError := E.Message;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  // Okunamayan dosyada önceki dosyanın değerleri ekranda kalmaz.
  ShowFile(LFile);
  lblFile.Caption := TPath.GetFileName(AFileName);
  if LError <> '' then
    lblInfo.Caption := LError;
end;

procedure TfrmContractFile.ShowFile(const AFile: TContractFile);
begin
  ShowGeneral(AFile);
  ShowRooms(AFile);
  ShowPeriods(AFile);
  ShowPaxes(AFile);
  ShowActions(AFile);
  mmoNotes.Lines.Text := string.Join(sLineBreak + sLineBreak, AFile.Notes);
  ShowChecks(AFile);
  SizeGrids;
end;

procedure TfrmContractFile.ShowGeneral(const AFile: TContractFile);
var
  LRows: TArray<TRecordRow>;

  procedure Add(const ATitle: string; const AValue: string);
  begin
    LRows := LRows + [TRecordRow.Create(Length(LRows) + 1, [ATitle, AValue])];
  end;

begin
  LRows := nil;
  Add(TLocalizer.Caption(C_CAP_HOTEL, 'Hotel'), AFile.HotelName);
  Add(TLocalizer.Caption(C_CAP_HOTEL_CODE, 'Hotel Code'), AFile.HotelCode);
  Add('Giata', AFile.GiataCode);
  Add(TLocalizer.Text('Contracts.FileAgency', 'Agency'), AFile.AgencyName);
  Add(TLocalizer.Caption(C_CAP_SEASON, 'Season'), Trim(AFile.SeasonName + ' ' + NumberText(AFile.SeasonYear)));
  Add(TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), DateText(AFile.DateFrom));
  Add(TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), DateText(AFile.DateTo));
  Add(TLocalizer.Caption(C_CAP_CURRENCY, 'Currency'), AFile.CurrencyName);
  Add(TLocalizer.Caption(C_CAP_PRICING, 'Pricing'), AFile.PriceType);
  Add(TLocalizer.Caption(C_CAP_ALLOTMENT, 'Allotment'), NumberText(AFile.TotalAllotment));
  Add(TLocalizer.Caption(C_CAP_INFANT_AGE, 'Age of Infant'), NumberText(AFile.InfantAge));
  Add(TLocalizer.Caption(C_CAP_SIGNED_DATE, 'Signed Date'), DateText(AFile.SignedAt));
  Add(TLocalizer.Caption(C_CAP_PAYMENT, 'Payment'), AFile.PaymentNote);
  FGeneralGrid.SetRows(LRows, C_NO_ID);
end;

// Her dönem bir kolondur.
procedure TfrmContractFile.ShowRooms(const AFile: TContractFile);
var
  LIndex: Integer;
  LRate: Double;
  LRight: TRecordColumns;
  LRoom: TContractFileRoom;
  LRow: TArray<string>;
  LRows: TArray<TRecordRow>;
  LTitles: TArray<string>;
  LWidths: TArray<Integer>;
begin
  LTitles := [TLocalizer.Caption(C_CAP_CODE, 'Code'), TLocalizer.Caption(C_CAP_ROOM, 'Room'),
    TLocalizer.Caption(C_CAP_BASE_ROOM, 'Base Room'), TLocalizer.Caption(C_CAP_BOARD, 'Board'),
    TLocalizer.Caption(C_CAP_ALLOTMENT, 'Allotment'), 'Min', 'Max'];
  LWidths := [70, 0, 80, 80, 90, 55, 55];
  LRight  := [4];
  LRows   := nil;
  for LIndex := 0 to High(AFile.Periods) do
  begin
    LTitles := LTitles + [AFile.Periods[LIndex].Code];
    LWidths := LWidths + [C_WIDTH_PRICE];
    if C_ROOM_COLUMNS + LIndex <= High(Byte) then
      Include(LRight, C_ROOM_COLUMNS + LIndex);
  end;
  for LRoom in AFile.Rooms do
  begin
    LRow := [LRoom.Code, LRoom.Details, LRoom.BaseCode, LRoom.BoardCode, NumberText(LRoom.Allotment), LRoom.MinPax,
      LRoom.MaxPax];
    for LRate in LRoom.Rates do
      LRow := LRow + [NumberText(LRate)];
    LRows := LRows + [TRecordRow.Create(Length(LRows) + 1, LRow)];
  end;
  FRoomGrid.SetColumns(LTitles, LWidths, LRight);
  FRoomGrid.SetRows(LRows, C_NO_ID);
end;

procedure TfrmContractFile.ShowPeriods(const AFile: TContractFile);
var
  LPeriod: TContractFilePeriod;
  LRange: TContractFileRange;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  for LPeriod in AFile.Periods do
  begin
    for LRange in LPeriod.Ranges do
      LRows := LRows + [TRecordRow.Create(Length(LRows) + 1, [LPeriod.Code, DateText(LRange.DateFrom),
        DateText(LRange.DateTo), IntToStr(Trunc(LRange.DateTo) - Trunc(LRange.DateFrom) + 1),
        IntToStr(LPeriod.ReleaseDays)])];
  end;
  FPeriodGrid.SetRows(LRows, C_NO_ID);
end;

procedure TfrmContractFile.ShowPaxes(const AFile: TContractFile);
var
  LAge: string;
  LIndex: Integer;
  LPax: TContractFilePax;
  LRight: TRecordColumns;
  LRow: TArray<string>;
  LRows: TArray<TRecordRow>;
  LTitles: TArray<string>;
  LType: string;
  LValue: string;
  LWidths: TArray<Integer>;
begin
  LTitles := [TLocalizer.Text('Contracts.FileDetails', 'Details'), TLocalizer.Caption(C_CAP_AGE, 'Age'),
    TLocalizer.Text('Contracts.FileKind', 'Kind')];
  LWidths := [0, 110, 110];
  LRight  := [];
  LRows   := nil;
  for LIndex := 0 to High(AFile.Periods) do
  begin
    LTitles := LTitles + [AFile.Periods[LIndex].Code];
    LWidths := LWidths + [C_WIDTH_PRICE];
    if C_PAX_COLUMNS + LIndex <= High(Byte) then
      Include(LRight, C_PAX_COLUMNS + LIndex);
  end;
  for LPax in AFile.PaxRows do
  begin
    LAge := '';
    if LPax.AgeTo > 0 then
      LAge := ContractNumberText(LPax.AgeFrom) + C_RANGE + ContractNumberText(LPax.AgeTo);
    LType := TLocalizer.Text('Contracts.FileReduction', 'Reduction');
    if LPax.Kind = pkRate then
      LType := TLocalizer.Text('Contracts.FileRate', 'Amount');
    LRow := [LPax.Details, LAge, LType];
    for LIndex := 0 to High(LPax.Amounts) do
    begin
      LValue := ContractNumberText(LPax.Amounts[LIndex]);
      if LPax.Kind = pkReduction then
        LValue := ContractNumberText(LPax.Amounts[LIndex] * C_PERCENT) + ' %';
      LRow := LRow + [LValue];
    end;
    LRows := LRows + [TRecordRow.Create(Length(LRows) + 1, LRow)];
  end;
  FPaxGrid.SetColumns(LTitles, LWidths, LRight);
  FPaxGrid.SetRows(LRows, C_NO_ID);
end;

procedure TfrmContractFile.ShowActions(const AFile: TContractFile);
var
  LAction: TContractFileAction;
  LName: string;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  for LAction in AFile.Actions do
  begin
    case LAction.Kind of
      akEarlyBooking:
        LName := 'Early Booking';
      akLongStay:
        LName := 'Long Stay';
    else
      LName := '';
    end;
    if LAction.Kind = akOther then
      LRows := LRows + [TRecordRow.Create(Length(LRows) + 1, [LName, '', '', '', '', '', LAction.Details])]
    else
      LRows := LRows + [TRecordRow.Create(Length(LRows) + 1, [LName, NumberText(LAction.Percent),
        DateText(LAction.SalesTo), NumberText(LAction.Nights), NumberText(LAction.PaymentPercent),
        DateText(LAction.PaymentDate), LAction.Details])];
  end;
  FActionGrid.SetRows(LRows, C_NO_ID);
end;

procedure TfrmContractFile.ShowChecks(const AFile: TContractFile);
var
  LIssue: TContractFileIssue;
  LRows: TArray<TRecordRow>;
begin
  LRows := nil;
  for LIssue in AFile.Issues do
    LRows := LRows + [TRecordRow.Create(Length(LRows) + 1, [IssueText(LIssue.Kind), LIssue.Details])];
  FCheckGrid.SetRows(LRows, C_NO_ID);
  tabChecks.Caption := Format('%s (%d)', [TLocalizer.Text('Contracts.FileChecks', 'Checks'), Length(LRows)]);
  lblInfo.Caption   := TLocalizer.Text('Contracts.FilePreviewHint',
    'This is a preview. Nothing is saved. Look at the Checks tab before you use the values.');
end;

procedure TfrmContractFile.SizeGrids;
begin
  if FCheckGrid = nil then
    Exit;
  FGeneralGrid.SizeColumns;
  FRoomGrid.SizeColumns;
  FPeriodGrid.SizeColumns;
  FPaxGrid.SizeColumns;
  FActionGrid.SizeColumns;
  FCheckGrid.SizeColumns;
end;

procedure TfrmContractFile.FormResize(Sender: TObject);
begin
  SizeGrids;
end;

// Hiç açılmamış sekmenin tablosu ilk görünüşünde gerçek genişliğini alır.
procedure TfrmContractFile.pgcDetailsChange(Sender: TObject);
begin
  SizeGrids;
end;

end.
