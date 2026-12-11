unit uSystemCatalog;

interface

uses
  uApiClient;

const
  C_SYSTEM_TYPE_MODULES   = 1012;
  C_SYSTEM_TYPE_FORMS     = 1013;
  C_SYSTEM_TYPE_REPORTS   = 1014;
  C_SYSTEM_PRODUCT_TRAVEL = 10118;  // HappyVerse for Travel

type
  /// [system].[System] tablosundan bir modül, form ya da rapor kaydı.
  ///   ModuleID  kaydın Module alanı: modülde ana modül, form ve raporda bağlı olduğu modül
  ///   Order     0: başlık kaydı (ana modül, form grubu); > 0: başlığın altındaki kayıt
  ///   Name      kullanıcının dilindeki ad (yoksa İngilizcesi)
  TSystemRow = record
    SystemID: Integer;
    RecordType: Integer;
    ModuleID: Integer;
    Order: Integer;
    IconID: Integer;
    Name: string;
  end;

  /// Ürünün (HappyVerse for Travel) modül, form ve rapor kayıtlarının bellekteki kopyası.
  /// Girişten sonra bir kez yüklenir (Load); menü ve modül ekranları sunucuya yeniden sormaz
  /// (kullanıcı kararı 02.12.2026). Yalnızca aktif (Status = 1) kayıtlar tutulur; sıra sunucunun
  /// standart sırasıdır (Type, Group, Lines, Order). Dil değişince ya da yeniden girişte Load yinelenir.
  /// Kullanım:
  ///   TSystemCatalog.Load(FClient, TLocalizer.Language);
  ///   LForms := TSystemCatalog.Rows(C_SYSTEM_TYPE_FORMS, LModuleID);
  TSystemCatalog = class
  strict private
    class var FRows: TArray<TSystemRow>;
    class procedure AddRows(const AJson: string); static;
  public
    class procedure Clear; static;
    /// Üç türü sunucudan okur. Hata olursa exception yükselir; o ana kadar okunan türler bellekte kalır.
    class procedure Load(AClient: THVApiClient; const ALanguage: string); static;
    /// Türün kayıtları; AModuleID > 0 ise yalnızca Module alanı bu olanlar.
    class function Rows(AType: Integer; AModuleID: Integer = 0): TArray<TSystemRow>; static;
    /// Kaydın yan menüdeki simgesi (simge yazı tipindeki karakter); atanmamışsa ADefault.
    /// Simgeler C_GLYPHS listesindedir; kodlar Other operations > Font icons sayfasından seçilir.
    ///   FNav.AddItem(LRow.Name, TSystemCatalog.Glyph(LRow.SystemID, C_GLYPH_PAGE), LRow.SystemID);
    class function Glyph(ASystemID: Integer; const ADefault: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  uJsonHelper;

const
  C_ENTITY_SYSTEM = 'system';
  C_STATUS_ACTIVE = 1;

type
  TSystemGlyph = record
    SystemID: Integer;
    Glyph: string;
  end;

const
  // Modül ve form simgeleri (kullanıcı seçimi 02.12.2026). Yeni simge: satır eklenir, dizi sınırı artırılır.
  // Benzer adlı modüller aynı simgeyi taşır (ör. üç Tours modülü).
  C_GLYPHS: array[0..21] of TSystemGlyph = (
    (SystemID: 10126; Glyph: #$E9A4),   // Definitions
    (SystemID: 10127; Glyph: #$E7F4),   // System Definitions
    (SystemID: 10133; Glyph: #$E9F5),   // Common Definitions
    (SystemID: 10128; Glyph: #$E731),   // Tour Operators
    (SystemID: 10129; Glyph: #$EC0B),   // Hotels
    (SystemID: 10130; Glyph: #$E7E3),   // Excursions
    (SystemID: 10132; Glyph: #$E806),   // Transfer Operations
    (SystemID: 10131; Glyph: #$E709),   // Flights
    (SystemID: 10135; Glyph: #$EC0B),   // Contracts > Hotel
    (SystemID: 10136; Glyph: #$E7E3),   // Contracts > Tours
    (SystemID: 10137; Glyph: #$E806),   // Contracts > Transfer and Services
    (SystemID: 10144; Glyph: #$E7E3),   // Operations > Tours
    (SystemID: 10145; Glyph: #$E806),   // Operations > Transfer Operation
    (SystemID: 10138; Glyph: #$EB05),   // Contracts > Yield
    (SystemID: 10140; Glyph: #$E909),   // Contracts > Online
    (SystemID: 10146; Glyph: #$E909),   // Operations > Online Services
    (SystemID: 10151; Glyph: #$E909),   // Back Office > Online Transactions
    // Formlar (modülün yan menüsü)
    (SystemID: 11302; Glyph: #$ED43),   // System Definitions > Products
    (SystemID: 11303; Glyph: #$E8A9),   // System Definitions > Modules
    (SystemID: 11304; Glyph: #$E737),   // System Definitions > Forms
    (SystemID: 11305; Glyph: #$E749),   // System Definitions > Reports
    (SystemID: 10473; Glyph: #$E8D4)    // System Definitions > Profiles
  );

class procedure TSystemCatalog.Clear;
begin
  FRows := nil;
end;

class procedure TSystemCatalog.AddRows(const AJson: string);
var
  LIndex: Integer;
  LItem: TSystemRow;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LRow: TJSONObject;
begin
  LJson := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LJson is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LJson), 'items');
    if LItems is TJSONArray then
    begin
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
        begin
          LRow := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          if TJsonHelper.Int(LRow, 'Status') = C_STATUS_ACTIVE then
          begin
            LItem.SystemID   := TJsonHelper.Int(LRow, 'SystemID');
            LItem.RecordType := TJsonHelper.Int(LRow, 'Type');
            LItem.ModuleID   := TJsonHelper.Int(LRow, 'Module');
            LItem.Order      := TJsonHelper.Int(LRow, 'Order');
            LItem.IconID     := TJsonHelper.Int(LRow, 'IconID');
            LItem.Name       := TJsonHelper.Str(LRow, 'NameUser');
            if LItem.Name = '' then
              LItem.Name := TJsonHelper.Str(LRow, 'NameEN');
            FRows := FRows + [LItem];
          end;
        end;
      end;
    end;
  finally
    LJson.Free;
  end;
end;

class procedure TSystemCatalog.Load(AClient: THVApiClient; const ALanguage: string);
const
  C_TYPES: array[0..2] of Integer = (C_SYSTEM_TYPE_MODULES, C_SYSTEM_TYPE_FORMS, C_SYSTEM_TYPE_REPORTS);
var
  LType: Integer;
begin
  Clear;
  for LType in C_TYPES do
    AddRows(AClient.EntityList(C_ENTITY_SYSTEM, Format('{"Language":"%s","Type":%d,"Product":%d}',
      [ALanguage, LType, C_SYSTEM_PRODUCT_TRAVEL])));
end;

class function TSystemCatalog.Glyph(ASystemID: Integer; const ADefault: string): string;
var
  LGlyph: TSystemGlyph;
begin
  Result := ADefault;
  for LGlyph in C_GLYPHS do
  begin
    if LGlyph.SystemID = ASystemID then
      Result := LGlyph.Glyph;
  end;
end;

class function TSystemCatalog.Rows(AType: Integer; AModuleID: Integer): TArray<TSystemRow>;
var
  LRow: TSystemRow;
begin
  Result := nil;
  for LRow in FRows do
  begin
    if (LRow.RecordType = AType) and ((AModuleID <= 0) or (LRow.ModuleID = AModuleID)) then
      Result := Result + [LRow];
  end;
end;

end.
