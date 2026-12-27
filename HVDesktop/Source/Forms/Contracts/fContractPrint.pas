unit fContractPrint;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  uRecordGrid;

type
  /// Belge nereye gider: Excel ya da PDF dosyasına, yazıcıya.
  TContractPrintTarget = (cptExcel, cptPrinter, cptPdf);

  TContractPrintOptions = record
    Target: TContractPrintTarget;
    /// GetContractPrintsList'in seçenek parametreleri; süslü parantezsiz JSON çiftleridir ("Rooms":1,...).
    FilterPairs: string;
  end;

  /// Kontrat belgesinin seçenekleri (eski sistemin "Contract Print Options" penceresi): basılacak bölümler ve belgenin
  /// hangi operatör için hazırlanacağı. Operatör, Tour Operator Based işaretliyse listeden seçilir.
  TfrmContractPrint = class(TForm)
    pnlTitle: TPanel;
    lblTitle: TLabel;
    grdShares: TDrawGrid;
    pnlOptions: TPanel;
    chkCombinations: TCheckBox;
    chkRooms: TCheckBox;
    chkPeriods: TCheckBox;
    chkChildPolicies: TCheckBox;
    chkOtherTerms: TCheckBox;
    chkRoomFeatures: TCheckBox;
    chkOperatorBased: TCheckBox;
    chkAverages: TCheckBox;
    chkHotelChain: TCheckBox;
    pnlButtons: TPanel;
    btnExcel: TButton;
    btnPrint: TButton;
    btnPdf: TButton;
    btnCancel: TButton;
    procedure btnExcelClick(Sender: TObject);
    procedure btnPdfClick(Sender: TObject);
    procedure btnPrintClick(Sender: TObject);
    procedure chkOperatorBasedClick(Sender: TObject);
    procedure FormResize(Sender: TObject);
  strict private
    FShareGrid: TRecordGrid;
    FShares: TArray<TRecordRow>;
    FTarget: TContractPrintTarget;
    procedure Choose(ATarget: TContractPrintTarget);
    function FilterPairs: string;
    procedure Setup(const AShares: TArray<TRecordRow>);
    procedure ShareSelected(Sender: TObject);
    procedure UpdateState;
  public
    destructor Destroy; override;
    /// AShares: kontratın paylaşıldığı operatörler; satırın numarası OperatorID, hücreleri ekranın Shares tablosundaki
    /// gibidir. Vazgeçilirse False döner.
    class function Execute(const AShares: TArray<TRecordRow>; out AOptions: TContractPrintOptions): Boolean; static;
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils,
  uAppTheme,
  uLocalizer,
  uNavPane;

const
  C_CAP_PRINT      = 10184;   // Print (Yazdır)
  C_CAP_OPERATOR   = 10035;   // Tour Operator (Tur Operatörü)
  C_CAP_SHARING    = 14319;   // Sharing (Paylaşım)
  C_CAP_EXPORTABLE = 12714;   // Exportable (Export Edilebilir)
  C_CAP_DATE_FROM  = 10747;   // Date From (Başlama Tarihi)
  C_CAP_DATE_TO    = 10748;   // Date To (Bitiş Tarihi)
  C_CAP_SALES_FROM = 22320;   // Sales Start Date (Satış Başlama)
  C_CAP_SALES_TO   = 22321;   // Sales End Date (Satış Bitiş)
  C_NO_ID          = 0;

{ TfrmContractPrint }

class function TfrmContractPrint.Execute(const AShares: TArray<TRecordRow>;
  out AOptions: TContractPrintOptions): Boolean;
var
  LForm: TfrmContractPrint;
begin
  AOptions := Default(TContractPrintOptions);
  LForm    := TfrmContractPrint.Create(Application);
  try
    LForm.Setup(AShares);
    Result := LForm.ShowModal = mrOk;
    if Result then
    begin
      AOptions.Target      := LForm.FTarget;
      AOptions.FilterPairs := LForm.FilterPairs;
    end;
  finally
    LForm.Free;
  end;
end;

destructor TfrmContractPrint.Destroy;
begin
  OnResize := nil;
  inherited;
end;

procedure TfrmContractPrint.Setup(const AShares: TArray<TRecordRow>);
begin
  FShares := AShares;
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlTitle, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlOptions, C_NAV_COLOR_CONTENT);
  TNavPane.ColorPanel(pnlButtons, C_NAV_COLOR_CONTENT);
  Caption    := TLocalizer.Caption(C_CAP_PRINT, 'Print');
  FShareGrid := TRecordGrid.CreateFor(grdShares, [TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'),
    TLocalizer.Caption(C_CAP_SHARING, 'Sharing'), TLocalizer.Caption(C_CAP_EXPORTABLE, 'Exportable'),
    TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'),
    TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Start Date'), TLocalizer.Caption(C_CAP_SALES_TO, 'Sales End Date')],
    [0, 90, 110, 95, 95, 95, 95], []);
  FShareGrid.OnSelect := ShareSelected;
  FShareGrid.SetRows(FShares, C_NO_ID);
  chkOperatorBased.Enabled := FShares <> nil;
  UpdateState;
end;

procedure TfrmContractPrint.FormResize(Sender: TObject);
begin
  if FShareGrid <> nil then
    FShareGrid.SizeColumns;
end;

// Operatöre göre belgede liste açılır ve ilk operatör seçilir; değilse seçim kalkar.
procedure TfrmContractPrint.chkOperatorBasedClick(Sender: TObject);
begin
  if chkOperatorBased.Checked and (FShares <> nil) then
    FShareGrid.SelectID(FShares[0].ID)
  else
    FShareGrid.ClearSelection;
  UpdateState;
end;

// Listeden operatör seçmek seçeneği de açar.
procedure TfrmContractPrint.ShareSelected(Sender: TObject);
var
  LOperatorID: Integer;
begin
  LOperatorID := FShareGrid.CurrentID;
  if not chkOperatorBased.Checked then
  begin
    chkOperatorBased.Checked := True;
    FShareGrid.SelectID(LOperatorID);
  end;
  UpdateState;
end;

procedure TfrmContractPrint.UpdateState;
var
  LReady: Boolean;
begin
  LReady           := not chkOperatorBased.Checked or (FShareGrid.CurrentID <> C_NO_ID);
  btnExcel.Enabled := LReady;
  btnPrint.Enabled := LReady;
  btnPdf.Enabled   := LReady;
end;

function TfrmContractPrint.FilterPairs: string;
var
  LOperatorID: Integer;
begin
  LOperatorID := C_NO_ID;
  if chkOperatorBased.Checked then
    LOperatorID := FShareGrid.CurrentID;
  Result := Format('"OperatorID":%d,"Combinations":%d,"Rooms":%d,"Periods":%d,"ChildPolicies":%d,"OtherTerms":%d,' +
    '"RoomFeatures":%d,"Averages":%d,"HotelChain":%d', [LOperatorID, Ord(chkCombinations.Checked),
    Ord(chkRooms.Checked), Ord(chkPeriods.Checked), Ord(chkChildPolicies.Checked), Ord(chkOtherTerms.Checked),
    Ord(chkRoomFeatures.Checked), Ord(chkAverages.Checked), Ord(chkHotelChain.Checked)]);
end;

procedure TfrmContractPrint.Choose(ATarget: TContractPrintTarget);
begin
  FTarget     := ATarget;
  ModalResult := mrOk;
end;

procedure TfrmContractPrint.btnExcelClick(Sender: TObject);
begin
  Choose(cptExcel);
end;

procedure TfrmContractPrint.btnPdfClick(Sender: TObject);
begin
  Choose(cptPdf);
end;

procedure TfrmContractPrint.btnPrintClick(Sender: TObject);
begin
  Choose(cptPrinter);
end;

end.
