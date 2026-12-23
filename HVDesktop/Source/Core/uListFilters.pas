unit uListFilters;

interface

type
  /// Liste ekranının ek süzgeci: Field hem liste yordamının parametresi hem kayıttaki alandır; seçenekler alanın
  /// seçim bağlantısından (TEntityLookups) gelir.
  TListFilterField = record
    Field: string;
    CaptionID: Integer;
    Title: string;
  end;

  /// Hangi tanım listesinde hangi ek süzgeçlerin göründüğü (web karşılığı: HVWeb/src/lib/listFilters.ts; ikisi
  /// birlikte değişir). Tablodaki her listede durum süzgeci vardır ve liste aktif kayıtlarla açılır; yordamı @Status
  /// almalıdır. Ekran tanımındaki seçim kutusu (TEntityDef.ListFilter) ve yan listeyle birlikte bir ekranda en çok
  /// üç süzgeç olur (kullanıcı kararı 23.12.2026; Hotels hariç).
  TListFilters = class
  public
    /// Liste tabloda yoksa False (ek süzgeç de durum süzgeci de yok). True iken AFields boş olabilir (yalnızca durum).
    class function TryFind(const AEntity: string; ATypeValue: Integer;
      out AFields: TArray<TListFilterField>): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

type
  TListFilterItem = record
    Entity: string;
    /// Alt tanımın türü; 0 = tablonun bütün türleri.
    TypeValue: Integer;
    /// Boşsa listede yalnızca durum süzgeci vardır.
    Filter: TListFilterField;
  end;

const
  C_ITEMS: array[0..32] of TListFilterItem = (
    (Entity: 'hotels'; TypeValue: 0; Filter: (Field: 'ClassID'; CaptionID: 10916; Title: 'Class')),
    (Entity: 'hotels'; TypeValue: 0; Filter: (Field: 'SubRegionID'; CaptionID: 10539; Title: 'Sub Region')),
    (Entity: 'operators'; TypeValue: 0; Filter: (Field: 'CountryID'; CaptionID: 10664; Title: 'Country')),
    (Entity: 'company'; TypeValue: 0; Filter: (Field: 'CountryID'; CaptionID: 10664; Title: 'Country')),
    (Entity: 'compania'; TypeValue: 0; Filter: (Field: ''; CaptionID: 0; Title: '')),
    (Entity: 'rooms'; TypeValue: 0; Filter: (Field: 'CategoryID'; CaptionID: 11950; Title: 'Room type')),
    (Entity: 'excursions'; TypeValue: 10402; Filter: (Field: 'RegionID'; CaptionID: 11074; Title: 'City')),
    (Entity: 'excursions'; TypeValue: 10403; Filter: (Field: 'RegionID'; CaptionID: 10538; Title: 'Region')),
    (Entity: 'excursions'; TypeValue: 10404; Filter: (Field: 'RegionID'; CaptionID: 10538; Title: 'Region')),
    (Entity: 'excursions'; TypeValue: 10409; Filter: (Field: 'RegionID'; CaptionID: 10538; Title: 'Region')),
    (Entity: 'commons'; TypeValue: 0; Filter: (Field: ''; CaptionID: 0; Title: '')),
    (Entity: 'financials'; TypeValue: 0; Filter: (Field: ''; CaptionID: 0; Title: '')),
    (Entity: 'geographics'; TypeValue: 1112; Filter: (Field: 'UpperID'; CaptionID: 10535; Title: 'Continent')),
    (Entity: 'geographics'; TypeValue: 1113; Filter: (Field: 'UpperID'; CaptionID: 10664; Title: 'Country')),
    (Entity: 'geographics'; TypeValue: 1114; Filter: (Field: 'UpperID'; CaptionID: 11074; Title: 'City')),
    (Entity: 'geographics'; TypeValue: 1115; Filter: (Field: 'UpperID'; CaptionID: 10538; Title: 'Region')),
    (Entity: 'geographics'; TypeValue: 1116; Filter: (Field: 'UpperID'; CaptionID: 11074; Title: 'City')),
    (Entity: 'geographics'; TypeValue: 1117; Filter: (Field: 'UpperID'; CaptionID: 10540; Title: 'Airport')),
    (Entity: 'geographics'; TypeValue: 1121; Filter: (Field: 'UpperID'; CaptionID: 10538; Title: 'Region')),
    (Entity: 'geographics'; TypeValue: 1122; Filter: (Field: 'UpperID'; CaptionID: 11074; Title: 'City')),
    (Entity: 'geographics'; TypeValue: 1123; Filter: (Field: 'UpperID'; CaptionID: 11890; Title: 'Currency')),
    (Entity: 'system'; TypeValue: 0; Filter: (Field: ''; CaptionID: 0; Title: '')),
    (Entity: 'users'; TypeValue: 0; Filter: (Field: 'ProfileID'; CaptionID: 10730; Title: 'Profile')),
    (Entity: 'users'; TypeValue: 0; Filter: (Field: 'DepartmentID'; CaptionID: 11972; Title: 'Department')),
    (Entity: 'persons'; TypeValue: 0; Filter: (Field: 'CompanyID'; CaptionID: 10766; Title: 'Company')),
    (Entity: 'vehicles'; TypeValue: 0; Filter: (Field: 'TypeID'; CaptionID: 16054; Title: 'Vehicle Type')),
    (Entity: 'defaults'; TypeValue: 0; Filter: (Field: 'CompanyID'; CaptionID: 10392; Title: 'Transfer Company')),
    (Entity: 'parameters'; TypeValue: 0; Filter: (Field: ''; CaptionID: 0; Title: '')),
    (Entity: 'flights'; TypeValue: 0; Filter: (Field: ''; CaptionID: 0; Title: '')),
    (Entity: 'operations'; TypeValue: 0; Filter: (Field: ''; CaptionID: 0; Title: '')),
    (Entity: 'regions'; TypeValue: 0; Filter: (Field: ''; CaptionID: 0; Title: '')),
    (Entity: 'routehotels'; TypeValue: 0; Filter: (Field: ''; CaptionID: 0; Title: '')),
    (Entity: 'routesubregions'; TypeValue: 0; Filter: (Field: ''; CaptionID: 0; Title: '')));

class function TListFilters.TryFind(const AEntity: string; ATypeValue: Integer;
  out AFields: TArray<TListFilterField>): Boolean;
var
  LItem: TListFilterItem;
begin
  Result  := False;
  AFields := nil;
  for LItem in C_ITEMS do
  begin
    if SameText(LItem.Entity, AEntity) then
    begin
      Result := True;
      if (LItem.Filter.Field <> '') and ((LItem.TypeValue = 0) or (LItem.TypeValue = ATypeValue)) then
        AFields := AFields + [LItem.Filter];
    end;
  end;
end;

end.
