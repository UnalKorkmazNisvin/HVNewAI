unit uContractMarkets;

interface

uses
  Vcl.CheckLst,
  uContractTexts;

type
  /// Kontratın pazarı ve ülkeleri (fContractEdit, fContractCopy). Pazar, pazar grubu (Avrupa, CIS) ya da operasyonel
  /// bir ülkedir. Grup seçiliyse ülke listesi o grubun ülkeleridir; ülke seçiliyse ya da pazar yoksa operasyonel
  /// ülkelerin hepsidir.
  TContractMarkets = class sealed
  strict private
    class function Contains(const AIDs: string; AID: Integer): Boolean; static;
  public
    /// Aranabilir listeden pazar seçtirir. Vazgeçilirse False döner ve AMarketID değişmez.
    class function Pick(const AChoices: TArray<TContractChoice>; var AMarketID: Integer): Boolean; static;
    class function MarketName(const AChoices: TArray<TContractChoice>; AMarketID: Integer): string; static;
    /// Pazarın ülkeleri (virgüllü numaralar): grubun ülkeleri ya da ülkenin kendisi.
    class function CountryIDs(const AChoices: TArray<TContractChoice>; AMarketID: Integer): string; static;
    /// Ülke listesini doldurur; ACheckedIDs işaretli ve en üsttedir. Pazarın dışında kalan kayıtlı ülke de listede
    /// durur: kontratın ülkesi sessizce silinmesin.
    class procedure Fill(AList: TCheckListBox; const AChoices: TArray<TContractChoice>; AMarketID: Integer;
      const ACheckedIDs: string); static;
    /// İşaretli ülkeler (virgüllü numaralar).
    class function CheckedIDs(AList: TCheckListBox): string; static;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  uEntityDefs,
  uEntityLookups,
  uLocalizer,
  fEntityPicker;

const
  C_CAP_MARKETS     = 10547;   // Markets (Pazarlar)
  C_CAP_RECORD_NAME = 11195;   // Record Name (Kayıt İsmi)
  C_CAP_RECORD_NO   = 10616;   // Record # (Kayıt No)
  C_CAP_RECORD_CODE = 11196;   // Record Code (Kayıt Kodu)
  C_KIND_COUNTRY    = 'Country';
  C_KIND_MARKET     = 'Market';
  C_WIDTH_NAME      = 400;
  C_WIDTH_NO        = 120;
  C_WIDTH_CODE      = 120;
  C_NO_ID           = 0;

class function TContractMarkets.Contains(const AIDs: string; AID: Integer): Boolean;
begin
  Result := (',' + AIDs.Replace(' ', '') + ',').Contains(',' + IntToStr(AID) + ',');
end;

class function TContractMarkets.Pick(const AChoices: TArray<TContractChoice>; var AMarketID: Integer): Boolean;
var
  LChoice: TContractChoice;
  LColumns: TArray<TEntityColumn>;
  LRow: TEntityLookupRow;
  LRows: TArray<TEntityLookupRow>;
begin
  SetLength(LColumns, 3);
  LColumns[0].FieldName := C_COLUMN_NAME;
  LColumns[0].Title     := TLocalizer.Caption(C_CAP_RECORD_NAME, 'Record Name');
  LColumns[0].Width     := C_WIDTH_NAME;
  LColumns[1].FieldName := 'ID';
  LColumns[1].Title     := TLocalizer.Caption(C_CAP_RECORD_NO, 'Record #');
  LColumns[1].Width     := C_WIDTH_NO;
  LColumns[2].FieldName := 'Code';
  LColumns[2].Title     := TLocalizer.Caption(C_CAP_RECORD_CODE, 'Record Code');
  LColumns[2].Width     := C_WIDTH_CODE;
  LRows := nil;
  // Sunucunun sırası: önce pazar grupları, sonra ülkeler. Kontratın operasyonel olmayan pazarı da görünür.
  for LChoice in AChoices do
  begin
    if (LChoice.Kind = C_KIND_MARKET) and (LChoice.IsOperational or (LChoice.ID = AMarketID)) then
    begin
      LRow        := Default(TEntityLookupRow);
      LRow.ID     := LChoice.ID;
      LRow.IconID := LChoice.IconID;
      LRow.Code   := LChoice.Code;
      LRow.Name   := LChoice.Name;
      LRow.Cells  := [LChoice.Name, IntToStr(LChoice.ID), LChoice.Code];
      LRows       := LRows + [LRow];
    end;
  end;
  Result := TfrmEntityPicker.ExecuteRows(LColumns, LRows, TLocalizer.Caption(C_CAP_MARKETS, 'Markets'), AMarketID);
end;

class function TContractMarkets.MarketName(const AChoices: TArray<TContractChoice>; AMarketID: Integer): string;
begin
  Result := ChoiceText(AChoices, C_KIND_MARKET, AMarketID);
end;

class function TContractMarkets.CountryIDs(const AChoices: TArray<TContractChoice>; AMarketID: Integer): string;
var
  LChoice: TContractChoice;
begin
  Result := '';
  for LChoice in AChoices do
  begin
    if LChoice.ID = AMarketID then
    begin
      if LChoice.Kind = C_KIND_COUNTRY then
        Result := IntToStr(AMarketID)
      else if (LChoice.Kind = C_KIND_MARKET) and (LChoice.CountryIDs <> '') then
        Result := LChoice.CountryIDs;
    end;
  end;
end;

class procedure TContractMarkets.Fill(AList: TCheckListBox; const AChoices: TArray<TContractChoice>;
  AMarketID: Integer; const ACheckedIDs: string);
var
  LChecked: Integer;
  LChoice: TContractChoice;
  LGroupIDs: string;
  LListed: Boolean;
begin
  LChecked  := 0;
  LGroupIDs := '';
  for LChoice in AChoices do
  begin
    if (LChoice.Kind = C_KIND_MARKET) and (LChoice.ID = AMarketID) then
      LGroupIDs := LChoice.CountryIDs;
  end;
  AList.Items.BeginUpdate;
  try
    AList.Items.Clear;
    for LChoice in AChoices do
    begin
      if LChoice.Kind = C_KIND_COUNTRY then
      begin
        LListed := LChoice.IsOperational;
        if LGroupIDs <> '' then
          LListed := Contains(LGroupIDs, LChoice.ID);
        if Contains(ACheckedIDs, LChoice.ID) then
        begin
          AList.Items.InsertObject(LChecked, LChoice.Name, TObject(NativeInt(LChoice.ID)));
          AList.Checked[LChecked] := True;
          Inc(LChecked);
        end
        else if LListed then
          AList.Items.AddObject(LChoice.Name, TObject(NativeInt(LChoice.ID)));
      end;
    end;
  finally
    AList.Items.EndUpdate;
  end;
end;

class function TContractMarkets.CheckedIDs(AList: TCheckListBox): string;
var
  LIDs: TStringList;
  LIndex: Integer;
begin
  LIDs := TStringList.Create;
  try
    for LIndex := 0 to AList.Items.Count - 1 do
    begin
      if AList.Checked[LIndex] then
        LIDs.Add(IntToStr(NativeInt(AList.Items.Objects[LIndex])));
    end;
    Result := string.Join(',', LIDs.ToStringArray);
  finally
    LIDs.Free;
  end;
end;

end.
