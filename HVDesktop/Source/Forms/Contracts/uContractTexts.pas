unit uContractTexts;

interface

uses
  System.Generics.Collections,
  System.JSON;

type
  /// Sunucunun verdiği seçim listesi satırı (Sql\093 GetContractsList @View 1; Sql\117 GetContractReportsList
  /// @Report 0).
  TContractChoice = record
    Kind: string;
    ID: Integer;
    Name: string;
    Code: string;
    IconID: Integer;
    /// Market, Country ve Currency satırlarında: operasyonel ülke ya da döviz; pazar grubunda True.
    IsOperational: Boolean;
    /// Pazar grubunun ülkeleri (virgüllü numaralar); ülke pazarında boş.
    CountryIDs: string;
    /// Season satırlarında sezonun dönemi (yyyy-mm-dd), diğerlerinde boş.
    DateFrom: string;
    DateTo: string;
    /// Operator satırlarında birlikte işaretlenen operatörlerin ortak kodu: C_JOINT_GROUP ya da ana kod.
    GroupCode: string;
  end;

  TJsonRowProc = reference to procedure(ARow: TJSONObject);

const
  /// Eski sistemde birlikte işaretlenen operatörler (Sql\093 JointOperators).
  C_JOINT_GROUP = '#JOINT';

// Kontrat ekranı ve raporlarının ortak hücre metinleri.

/// Aksiyonun tutarı: "15.00 %" ya da "7.50 + 3.50" (yetişkin + çocuk). Yönünü "Affect to Rate" söyler. APrefix alan
/// adlarının önekidir (ör. çakışma raporunda 'Other').
function ActionAmountText(ARow: TJSONObject; const APrefix: string = ''): string;
/// Aksiyonun koşulu: kural, pansiyon, seçenek, gün sınırı ve "7/6, 14/12" satırları.
function ActionRuleText(ARow: TJSONObject; const AChoices: TArray<TContractChoice>): string;
/// Seçim listesinde olmayan (ör. pasif) kayıt numarasıyla gösterilir; 0 boş metindir.
function ChoiceText(const AChoices: TArray<TContractChoice>; const AKind: string; AID: Integer): string;
/// Operatörün grubu (TContractChoice.GroupCode); listede olmayan (ör. pasif) operatörde boş.
function OperatorGroup(const AChoices: TArray<TContractChoice>; AOperatorID: Integer): string;
/// Kayıtta seçtirilecek satır mı: dövizlerden operasyonel olanlar, sezonlardan bitmemiş olanlar (süren ve gelecek).
/// Kaydın kendi değeri (ASelectedID) her zaman listededir.
function IsEntryChoice(const AChoice: TContractChoice; ASelectedID: Integer): Boolean;
/// Sayı bilgisayarın biçimiyle ve binlik ayracıyla ("1.234,50"); yalnızca okunan tablolar içindir.
function AmountText(ARow: TJSONObject; const AField: string): string;
/// AmountText'in adet için olanı: kuruş hanesi yalnızca varsa yazılır ("1.234").
function CountText(ARow: TJSONObject; const AField: string): string;
/// yyyy-mm-dd aralığı yılsız: "01.04 - 25.04".
function DayMonthRange(const AIsoFrom: string; const AIsoTo: string): string;
/// yyyy-mm-dd yılsız: "01.04".
function DayMonthText(const AIsoDate: string): string;
function JoinText(const ALeft: string; const ASeparator: string; const ARight: string): string;
/// yyyy-mm-dd bilgisayarın kısa biçimiyle; tarih değilse (ör. henüz yazılmakta) olduğu gibi döner.
function LocalDateText(const AIsoDate: string): string;
/// 0 "belirtilmedi" demektir ve boş gösterilir.
function NumberText(ARow: TJSONObject; const AField: string): string;
/// Kendi fiyatı olan dönemin ve fiyatını ondan alan (aynı kodlu) dönemlerin tarihleri, APeriods sırasıyla ve
/// her aralık kendi satırında (sLineBreak): "05.06 - 06.06", "10.06 - 13.06". Dönem listede yoksa boş.
function PeriodDatesText(APeriods: TObjectList<TJSONObject>; APeriodID: Integer): string;
function PriceText(ARow: TJSONObject; const AField: string): string;
/// Liste yanıtının (entities ucu) satırlarını ADo'ya verir; bütün satırların sayısını (sayfa değil) döndürür.
function ReadItems(const AJson: string; const ADo: TJsonRowProc): Integer;
/// "7 kal 6 öde" satırları ([{"Stay":7,"Pay":6}]): "7/6, 14/12".
function StayPayText(ARow: TJSONObject): string;

implementation

uses
  System.Math,
  System.SysUtils,
  uJsonHelper;

const
  C_KIND_CURRENCY        = 'Currency';
  C_KIND_OPERATOR        = 'Operator';
  C_KIND_SEASON          = 'Season';
  // Commons numaraları (Sql\102, 104)
  C_AMOUNT_PERCENT       = 14041;
  C_RELATION_BETWEEN     = 13982;
  C_NO_ID                = 0;
  C_FORMAT_PRICE         = '0.00#';
  C_FORMAT_AMOUNT        = '#,##0.00#';
  C_FORMAT_COUNT         = '#,##0.##';
  C_SEPARATOR            = ' | ';
  C_KIND_BOARD           = 'Board';
  C_KIND_ACTION_RELATION = 'ActionRelation';
  C_KIND_ACTION_OPTION   = 'ActionOption';

function StayPayText(ARow: TJSONObject): string;
var
  LIndex: Integer;
  LItem: TJSONValue;
  LRoot: TJSONValue;
begin
  Result := '';
  LRoot  := TJSONObject.ParseJSONValue(TJsonHelper.Str(ARow, 'StayPay'));
  try
    if LRoot is TJSONArray then
    begin
      for LIndex := 0 to TJSONArray(LRoot).Count - 1 do
      begin
        LItem := TJSONArray(LRoot).Items[LIndex];
        if LItem is TJSONObject then
          Result := JoinText(Result, ', ', TJsonHelper.Str(TJSONObject(LItem), 'Stay') + '/' +
            TJsonHelper.Str(TJSONObject(LItem), 'Pay'));
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

function OperatorGroup(const AChoices: TArray<TContractChoice>; AOperatorID: Integer): string;
var
  LChoice: TContractChoice;
begin
  Result := '';
  for LChoice in AChoices do
  begin
    if (LChoice.ID = AOperatorID) and (LChoice.Kind = C_KIND_OPERATOR) then
      Result := LChoice.GroupCode;
  end;
end;

function IsEntryChoice(const AChoice: TContractChoice; ASelectedID: Integer): Boolean;
begin
  Result := True;
  if AChoice.Kind = C_KIND_CURRENCY then
    Result := AChoice.IsOperational
  else if AChoice.Kind = C_KIND_SEASON then
    Result := (AChoice.DateTo = '') or (AChoice.DateTo >= FormatDateTime('yyyy-mm-dd', Date));
  Result := Result or (AChoice.ID = ASelectedID);
end;

function AmountText(ARow: TJSONObject; const AField: string): string;
begin
  Result := FormatFloat(C_FORMAT_AMOUNT, StrToFloatDef(TJsonHelper.Str(ARow, AField), 0, TFormatSettings.Invariant));
end;

function CountText(ARow: TJSONObject; const AField: string): string;
begin
  Result := FormatFloat(C_FORMAT_COUNT, StrToFloatDef(TJsonHelper.Str(ARow, AField), 0, TFormatSettings.Invariant));
end;

function DayMonthRange(const AIsoFrom: string; const AIsoTo: string): string;
begin
  Result := DayMonthText(AIsoFrom) + ' - ' + DayMonthText(AIsoTo);
end;

function DayMonthText(const AIsoDate: string): string;
begin
  Result := '';
  if AIsoDate <> '' then
    Result := Copy(AIsoDate, 9, 2) + '.' + Copy(AIsoDate, 6, 2);
end;

function JoinText(const ALeft: string; const ASeparator: string; const ARight: string): string;
begin
  Result := ALeft;
  if (ALeft <> '') and (ARight <> '') then
    Result := Result + ASeparator;
  Result := Result + ARight;
end;

function ReadItems(const AJson: string; const ADo: TJsonRowProc): Integer;
var
  LItem: TJSONValue;
  LItems: TJSONValue;
  LRoot: TJSONValue;
begin
  Result := 0;
  LRoot  := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LRoot is TJSONObject then
    begin
      LItems := TJsonHelper.Find(TJSONObject(LRoot), 'items');
      Result := TJsonHelper.Int(TJSONObject(LRoot), 'total');
    end;
    if LItems is TJSONArray then
    begin
      for LItem in TJSONArray(LItems) do
      begin
        if LItem is TJSONObject then
          ADo(TJSONObject(LItem));
      end;
      Result := Max(Result, TJSONArray(LItems).Count);
    end;
  finally
    LRoot.Free;
  end;
end;

function LocalDateText(const AIsoDate: string): string;
var
  LDate: TDateTime;
begin
  Result := AIsoDate;
  if TryEncodeDate(StrToIntDef(Copy(AIsoDate, 1, 4), 0), StrToIntDef(Copy(AIsoDate, 6, 2), 0),
    StrToIntDef(Copy(AIsoDate, 9, 2), 0), LDate) then
    Result := FormatDateTime(FormatSettings.ShortDateFormat, LDate);
end;

function NumberText(ARow: TJSONObject; const AField: string): string;
begin
  Result := TJsonHelper.Str(ARow, AField);
  if Result = '0' then
    Result := '';
end;

function PeriodDatesText(APeriods: TObjectList<TJSONObject>; APeriodID: Integer): string;
var
  LPeriod: TJSONObject;
begin
  Result := '';
  for LPeriod in APeriods do
  begin
    if (TJsonHelper.Int(LPeriod, 'PeriodID') = APeriodID) or
      (TJsonHelper.Int(LPeriod, 'MainPeriodID') = APeriodID) then
      Result := JoinText(Result, sLineBreak, DayMonthRange(TJsonHelper.Str(LPeriod, 'DateFrom'),
        TJsonHelper.Str(LPeriod, 'DateTo')));
  end;
end;

function PriceText(ARow: TJSONObject; const AField: string): string;
begin
  Result := FormatFloat(C_FORMAT_PRICE, StrToFloatDef(TJsonHelper.Str(ARow, AField), 0, TFormatSettings.Invariant),
    TFormatSettings.Invariant);
end;

function ChoiceText(const AChoices: TArray<TContractChoice>; const AKind: string;
  AID: Integer): string;
var
  LChoice: TContractChoice;
begin
  Result := '';
  if AID = C_NO_ID then
    Exit;
  for LChoice in AChoices do
  begin
    if (LChoice.ID = AID) and (LChoice.Kind = AKind) then
      Result := LChoice.Name;
  end;
  if Result = '' then
    Result := '#' + IntToStr(AID);
end;

function ActionAmountText(ARow: TJSONObject; const APrefix: string): string;
var
  LChildField: string;
begin
  LChildField := APrefix + 'ChildAmount';
  Result      := PriceText(ARow, APrefix + 'Amount');
  if TJsonHelper.Int(ARow, APrefix + 'AmountTypeID') = C_AMOUNT_PERCENT then
    Result := Result + ' %'
  else if StrToFloatDef(TJsonHelper.Str(ARow, LChildField), 0, TFormatSettings.Invariant) <> 0 then
    Result := Result + ' + ' + PriceText(ARow, LChildField);
end;

function ActionRuleText(ARow: TJSONObject; const AChoices: TArray<TContractChoice>): string;
var
  LLimit: string;
begin
  LLimit := NumberText(ARow, 'DayAgeMax');
  if LLimit <> '' then
  begin
    if TJsonHelper.Int(ARow, 'RelationID') = C_RELATION_BETWEEN then
      LLimit := TJsonHelper.Str(ARow, 'DayAgeMin') + ' - ' + LLimit
    else
      LLimit := '>= ' + LLimit;
  end;
  Result := ChoiceText(AChoices, C_KIND_ACTION_RELATION, TJsonHelper.Int(ARow, 'RelationID'));
  Result := JoinText(Result, C_SEPARATOR, ChoiceText(AChoices, C_KIND_BOARD, TJsonHelper.Int(ARow, 'BoardID')));
  Result := JoinText(Result, C_SEPARATOR,
    ChoiceText(AChoices, C_KIND_ACTION_OPTION, TJsonHelper.Int(ARow, 'OptionID')));
  Result := JoinText(Result, C_SEPARATOR, LLimit);
  Result := JoinText(Result, C_SEPARATOR, StayPayText(ARow));
end;

end.
