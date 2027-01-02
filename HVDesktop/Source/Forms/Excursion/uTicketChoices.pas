unit uTicketChoices;

interface

uses
  uFieldPanel;

type
  /// Bilet ekranlarının seçim listesi satırı (Sql\152 GetTicketSalesList @View 1); ParentID otelde alt bölge, alt
  /// bölgede bölgedir.
  TTicketChoice = record
    Kind: string;
    ID: Integer;
    Name: string;
    ParentID: Integer;
  end;

  /// Satış ekranının ve bilet penceresinin ortak seçim listeleri.
  TTicketChoices = class
  strict private
    FItems: TArray<TTicketChoice>;
  public
    procedure Load(const AJson: string);
    /// AKind türündeki satırlar; AParentID 0'dan farklıysa yalnızca ona bağlı olanlar. AllText boş değilse başa bu
    /// metinle 0 numaralı seçenek eklenir.
    function Choices(const AKind: string; const AAllText: string = ''; AParentID: Integer = 0): TArray<TFieldChoice>;
    /// Satış bu sistemde açık mı ('TicketEntryOpen').
    function EntryOpen: Boolean;
  end;

/// Görevsiz yolcular. Bebek koltuk tutmadığı için sayıya girmez; yalnızca bebek kalmışsa ayrıca yazılır ('1 Infant'),
/// yoksa görevsiz bebek fark edilmez. Kimse kalmamışsa boştur.
function UnplannedText(APax: Integer; AInfants: Integer): string;

implementation

uses
  System.JSON,
  System.SysUtils,
  uContractTexts,
  uJsonHelper,
  uLocalizer;

const
  C_KIND_ENTRY = 'EntryOpen';
  C_NO_ID      = 0;
  C_CAP_INFANT = 10676;   // Infant

function UnplannedText(APax: Integer; AInfants: Integer): string;
begin
  Result := '';
  if APax > 0 then
    Result := IntToStr(APax)
  else if AInfants > 0 then
    Result := Format('%d %s', [AInfants, TLocalizer.Caption(C_CAP_INFANT, 'Infant')]);
end;

procedure TTicketChoices.Load(const AJson: string);
var
  LItems: TArray<TTicketChoice>;
begin
  LItems := nil;
  ReadItems(AJson,
    procedure(ARow: TJSONObject)
    var
      LChoice: TTicketChoice;
    begin
      LChoice.Kind     := TJsonHelper.Str(ARow, 'Kind');
      LChoice.ID       := TJsonHelper.Int(ARow, 'ID');
      LChoice.Name     := TJsonHelper.Str(ARow, 'Name');
      LChoice.ParentID := TJsonHelper.Int(ARow, 'ParentID');
      LItems := LItems + [LChoice];
    end);
  FItems := LItems;
end;

function TTicketChoices.Choices(const AKind: string; const AAllText: string;
  AParentID: Integer): TArray<TFieldChoice>;
var
  LChoice: TTicketChoice;
begin
  Result := nil;
  if AAllText <> '' then
    Result := [TFieldChoice.Create(C_NO_ID, AAllText)];
  for LChoice in FItems do
  begin
    if SameText(LChoice.Kind, AKind) and ((AParentID = C_NO_ID) or (LChoice.ParentID = AParentID)) then
      Result := Result + [TFieldChoice.Create(LChoice.ID, LChoice.Name)];
  end;
end;

function TTicketChoices.EntryOpen: Boolean;
var
  LChoice: TTicketChoice;
begin
  Result := False;
  for LChoice in FItems do
    Result := Result or (SameText(LChoice.Kind, C_KIND_ENTRY) and (LChoice.ID = 1));
end;

end.
