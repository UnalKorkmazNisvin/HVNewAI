unit uOperationEntities;

interface

uses
  uEntityRepository;

type
  /// [operation] şemasındaki tabloların (operasyon personeli ...) genel "entities" uçlarına kaydı.
  /// Kalıp uCommonEntities ile aynıdır: tabloya özel servis ya da SQL metni yoktur; yordamın parametreleri
  /// veritabanından okunur. Yeni bir tablo = Sql klasöründe Get<X>List / Get<X>Item / Crud<X> yordamları +
  /// C_ENTITIES listesine bir satır. Yetki ve iş kuralları yordamların içindedir.
  TOperationEntities = class
  public
    /// Ad büyük/küçük harfe bakılmadan aranır; tablo bu listede yoksa False döner.
    class function TryFind(const AName: string; out AInfo: TEntityInfo): Boolean; static;
    /// Listedeki tüm tablolar (metadata ucu: GET v1/meta/entities).
    class function All: TArray<TEntityInfo>; static;
  end;

implementation

uses
  System.SysUtils;

const
  C_SCHEMA = 'operation';

  C_ENTITIES: array[0..17] of TEntityInfo = (
    // Operasyon personeli (Sql\019_operation_persons.sql): tur ve otel rehberleri, transfermanlar, sürücüler.
    // Liste hangi ekrandan açıldığını @View ile alır; yetki kaydın türünün (TypeID) formundan istenir.
    (Name: 'persons'; Schema: C_SCHEMA; ListProc: 'GetPersonsList'; ItemProc: 'GetPersonsItem';
     CrudProc: 'CrudPersons'; KeyParam: 'PersonID'),
    // Operasyon sözlüğü (Sql\051_operation_operations.sql): araç / uçak marka, model, tip ve yakıt tipi. Tür
    // @Types'tadır ([operation].[OperationTypes]); yetki türün formundan istenir.
    (Name: 'operations'; Schema: C_SCHEMA; ListProc: 'GetOperationsList'; ItemProc: 'GetOperationsItem';
     CrudProc: 'CrudOperations'; KeyParam: 'OperationID'),
    // Araç kartları (Sql\052_operation_vehicles.sql): tek ekran (11249), tür yok.
    (Name: 'vehicles'; Schema: C_SCHEMA; ListProc: 'GetVehiclesList'; ItemProc: 'GetVehiclesItem';
     CrudProc: 'CrudVehicles'; KeyParam: 'VehiclesID'),
    // Bölge kombinasyonları (Sql\053_operation_regions.sql): tek ekran (12248 Region Combinations), tür yok.
    (Name: 'regions'; Schema: C_SCHEMA; ListProc: 'GetRegionsList'; ItemProc: 'GetRegionsItem';
     CrudProc: 'CrudRegions'; KeyParam: 'RegionsID'),
    // Uçuş kodları (Sql\054_operation_flights.sql): tür @Types'tadır (1614 Flight Codes, 11254); yetki türün formundan.
    (Name: 'flights'; Schema: C_SCHEMA; ListProc: 'GetFlightsList'; ItemProc: 'GetFlightsItem';
     CrudProc: 'CrudFlights'; KeyParam: 'FlightsID'),
    // Operasyon ayarları (Sql\055_operation_parameters.sql): tek ekran (10226 Operational Settings), tür yok.
    (Name: 'parameters'; Schema: C_SCHEMA; ListProc: 'GetParametersList'; ItemProc: 'GetParametersItem';
     CrudProc: 'CrudParameters'; KeyParam: 'ParametersID'),
    // Alt bölge kombinasyonları (Sql\056): 12294 Sub Region Combinations (yetki Sql\058).
    (Name: 'subregions'; Schema: C_SCHEMA; ListProc: 'GetSubRegionsList'; ItemProc: 'GetSubRegionsItem';
     CrudProc: 'CrudSubRegions'; KeyParam: 'SubRegionsID'),
    // Havalimanından bölgeye ayarlar (Sql\056): tek ekran (12260 Airport Region Settings).
    (Name: 'airportregions'; Schema: C_SCHEMA; ListProc: 'GetAirportRegionsList'; ItemProc: 'GetAirportRegionsItem';
     CrudProc: 'CrudAirportRegions'; KeyParam: 'AirportRegionsID'),
    // Güzergah bölgeleri (Sql\057): 10224 Route Settings. Yeni bölge alt bölgelerini ve otellerini de ekler.
    (Name: 'routeregions'; Schema: C_SCHEMA; ListProc: 'GetRouteRegionsList'; ItemProc: 'GetRouteRegionsItem';
     CrudProc: 'CrudRouteRegions'; KeyParam: 'RouteRegionsID'),
    // Güzergah alt bölgeleri (Sql\057): 12295 Route Sub Region Settings (yetki Sql\058).
    (Name: 'routesubregions'; Schema: C_SCHEMA; ListProc: 'GetRouteSubRegionsList';
     ItemProc: 'GetRouteSubRegionsItem'; CrudProc: 'CrudRouteSubRegions'; KeyParam: 'RouteSubRegionsID'),
    // Güzergah otelleri (Sql\057): 10225 Hotel Settings.
    (Name: 'routehotels'; Schema: C_SCHEMA; ListProc: 'GetRouteHotelsList'; ItemProc: 'GetRouteHotelsItem';
     CrudProc: 'CrudRouteHotels'; KeyParam: 'RouteHotelsID'),
    // Operasyon varsayılanları (Sql\058_operation_defaults.sql): tek ekran (12293 Operation Defaults), tür yok.
    (Name: 'defaults'; Schema: C_SCHEMA; ListProc: 'GetDefaultsList'; ItemProc: 'GetDefaultsItem';
     CrudProc: 'CrudDefaults'; KeyParam: 'DefaultID'),
    // Transfer operasyonunun izleme ekranları (Sql\157): araç görevleri, uçaklar ve yolcular. @Type ekranı verir
    // (1 - 6), yetki o ekranın formundan istenir. Salt okunur.
    (Name: 'operationtasks'; Schema: C_SCHEMA; ListProc: 'GetOperationTasksList'; ItemProc: ''; CrudProc: '';
     KeyParam: 'TransferTaskID'),
    (Name: 'operationflights'; Schema: C_SCHEMA; ListProc: 'GetOperationFlightsList'; ItemProc: ''; CrudProc: '';
     KeyParam: 'FlightID'),
    (Name: 'operationguests'; Schema: C_SCHEMA; ListProc: 'GetOperationGuestsList'; ItemProc: ''; CrudProc: '';
     KeyParam: 'GuestTransferID'),
    // Transfer planlama (Sql\159): yolcuların planı ve araç görevleri. Tek kayıt ucu yoktur; anahtar plan günüdür
    // (yyyymmdd). @Type ekranı (1 - 3), @View listeyi seçer.
    (Name: 'operationplans'; Schema: C_SCHEMA; ListProc: 'GetOperationPlansList'; ItemProc: '';
     CrudProc: 'CrudOperationPlans'; KeyParam: 'PlanDay'),
    (Name: 'operationplantasks'; Schema: C_SCHEMA; ListProc: 'GetOperationPlansList'; ItemProc: '';
     CrudProc: 'CrudOperationPlanTasks'; KeyParam: 'TransferTaskID'),
    // Transfer operasyonunun kontrol ekranları, istatistikleri ve raporları (Sql\161). @Type formu (0 - 5) seçer;
    // @ReportID 0 tanımları, üstü raporun satırlarını verir. Salt okunur.
    (Name: 'transferreportcenter'; Schema: C_SCHEMA; ListProc: 'GetTransferReportCenterList'; ItemProc: '';
     CrudProc: ''; KeyParam: 'ReportID'));

class function TOperationEntities.TryFind(const AName: string; out AInfo: TEntityInfo): Boolean;
var
  LIndex: Integer;
begin
  Result := False;
  AInfo  := Default(TEntityInfo);
  for LIndex := Low(C_ENTITIES) to High(C_ENTITIES) do
  begin
    if not Result and SameText(C_ENTITIES[LIndex].Name, Trim(AName)) then
    begin
      AInfo  := C_ENTITIES[LIndex];
      Result := True;
    end;
  end;
end;

class function TOperationEntities.All: TArray<TEntityInfo>;
var
  LIndex: Integer;
begin
  SetLength(Result, Length(C_ENTITIES));
  for LIndex := Low(C_ENTITIES) to High(C_ENTITIES) do
    Result[LIndex - Low(C_ENTITIES)] := C_ENTITIES[LIndex];
end;

end.
