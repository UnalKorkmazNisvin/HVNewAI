unit uExcursionEntities;

interface

uses
  uEntityRepository;

type
  /// [excursion] şemasındaki tabloların (tur detayları, alış saatleri, rehber otelleri ...) genel "entities"
  /// uçlarına kaydı. Kalıp uOperationEntities ile aynıdır: tabloya özel servis ya da SQL metni yoktur; yordamın
  /// parametreleri veritabanından okunur. Yeni bir tablo = Sql klasöründe Get<X>List / Get<X>Item / Crud<X>
  /// yordamları + C_ENTITIES listesine bir satır. Yetki ve iş kuralları yordamların içindedir.
  TExcursionEntities = class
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
  C_SCHEMA = 'excursion';

  C_ENTITIES: array[0..15] of TEntityInfo = (
    // Tur detayları (Sql\065_excursion_details.sql): tek ekran (10204 Tour Details), tür yok. Liste @View ile
    // turları (1), kategorideki hizmetleri (2) ve kategorileri (3) de verir.
    (Name: 'excursiondetails'; Schema: C_SCHEMA; ListProc: 'GetExcursionDetailsList';
     ItemProc: 'GetExcursionDetailsItem'; CrudProc: 'CrudExcursionDetails'; KeyParam: 'DetailsID'),
    // Otel alış zamanları (Sql\066_excursion_pickuptimes.sql): tek ekran (10205 Pick Up Times). Types 101 alt
    // bölge, 103 otel satırıdır. Liste @View 1 ile turları verir; CREATE @SourceID ile turu kopyalar, @RegionID ile
    // bölgenin bütün alt bölgelerini ekler.
    (Name: 'pickuptimes'; Schema: C_SCHEMA; ListProc: 'GetPickUpTimesList';
     ItemProc: 'GetPickUpTimesItem'; CrudProc: 'CrudPickUpTimes'; KeyParam: 'PickUpsID'),
    // Rehber otelleri (Sql\067_excursion_guidehotels.sql): tek ekran (10207 Guides Hotels). Category 1 dönem, 2
    // operatör, 3 otel (MainID = dönem). Liste @View 1 ile rehberleri, 2 ile rehber kartındaki operatörleri verir;
    // CREATE @SourceID ile dönemi kopyalar, @RegionID / @SubRegionID ile bölgenin otellerini ekler.
    (Name: 'guidehotels'; Schema: C_SCHEMA; ListProc: 'GetGuideHotelsList';
     ItemProc: 'GetGuideHotelsItem'; CrudProc: 'CrudGuideHotels'; KeyParam: 'GuideHotelID'),
    // Satış durdurma (Sql\068_excursion_stops.sql): tek ekran (10208 Sales Parameters). Liste @View 0 tur x gün
    // tablosunu verir; CREATE tur + günün satışını durdurur / açar, @WeekDays ile kartın çalıştığı günleri yazar.
    (Name: 'stops'; Schema: C_SCHEMA; ListProc: 'GetStopsList';
     ItemProc: 'GetStopsItem'; CrudProc: 'CrudStops'; KeyParam: 'StopsID'),
    // Kokteyl saatleri (Sql\069_excursion_cocktails.sql): iki menü öğesi (10210 Cocktail Times, 10323 Cocktail Hours)
    // aynı ekranı açar; yordamlar ikisinden birindeki yetkiyi kabul eder. Liste @View 0 rehberin otellerini, 1
    // rehberleri, 2 otelin dil satırlarını verir; CREATE otel + gün kaydını ekler ya da günceller.
    (Name: 'cocktails'; Schema: C_SCHEMA; ListProc: 'GetCocktailsList';
     ItemProc: 'GetCocktailsItem'; CrudProc: 'CrudCocktails'; KeyParam: 'CocktailsID'),
    // Tur kontratları (Sql\150_excursion_tour_contracts.sql): Type 1 alış (10254 Costs), 2 satış (10257 Selling Rates).
    // Liste @View 0 kontratları, 1 @MainID kontratının promosyonlarını, 2 seçim listelerini verir. Fiyat ve paylaşım
    // listelerinde @View 1 (satışta 2 de) eklenebilecek kayıtlardır.
    (Name: 'tourcontracts'; Schema: C_SCHEMA; ListProc: 'GetTourContractsList';
     ItemProc: 'GetTourContractsItem'; CrudProc: 'CrudTourContracts'; KeyParam: 'ContractID'),
    (Name: 'tourcosts'; Schema: C_SCHEMA; ListProc: 'GetTourCostsList';
     ItemProc: 'GetTourCostsItem'; CrudProc: 'CrudTourCosts'; KeyParam: 'CostID'),
    (Name: 'toursales'; Schema: C_SCHEMA; ListProc: 'GetTourSalesList';
     ItemProc: 'GetTourSalesItem'; CrudProc: 'CrudTourSales'; KeyParam: 'SaleID'),
    (Name: 'tourshares'; Schema: C_SCHEMA; ListProc: 'GetTourSharesList';
     ItemProc: 'GetTourSharesItem'; CrudProc: 'CrudTourShares'; KeyParam: 'ShareID'),
    // Tur satışları (Sql\152_excursion_ticket_sales.sql): 10318 Satış (tür 0) ve 10317 Turlar Gezgini (tür 1) aynı
    // kayıtları gösterir. Liste @View 0 satışları, 1 seçim listelerini, 2 rehberin otellerini, 3 oteldeki
    // misafirleri, 4 boş biletleri, 5 fiyatı ve alış saatini, 6 yolcuları, 7 aynı misafirlerin diğer biletlerini
    // verir. Koçan listesinde @View 1 koçanın biletleri, 2 rehberler ve önerilen numaralardır.
    (Name: 'ticketsales'; Schema: C_SCHEMA; ListProc: 'GetTicketSalesList';
     ItemProc: 'GetTicketSalesItem'; CrudProc: 'CrudTicketSales'; KeyParam: 'TicketSaleID'),
    (Name: 'ticketpaxes'; Schema: C_SCHEMA; ListProc: 'GetTicketPaxesList';
     ItemProc: 'GetTicketPaxesItem'; CrudProc: 'CrudTicketPaxes'; KeyParam: 'TicketPaxID'),
    (Name: 'ticketbooklets'; Schema: C_SCHEMA; ListProc: 'GetTicketBookletsList';
     ItemProc: 'GetTicketBookletsItem'; CrudProc: 'CrudTicketBooklets'; KeyParam: 'BookletID'),
    // Tur transferleri (Sql\154_excursion_transfer_plans.sql): tek ekran (10319 Transferler), tür yok. Görev listesinde
    // @View 1 seçim listeleridir. Plan listesi @View 0 biletleri, 1 günün otellerini verir; planın anahtarı satıştır ve
    // OtherSales'teki satışlara da aynı plan yazılır. Kilit listesi günün turlarıdır.
    (Name: 'transfertasks'; Schema: C_SCHEMA; ListProc: 'GetTransferTasksList';
     ItemProc: 'GetTransferTasksItem'; CrudProc: 'CrudTransferTasks'; KeyParam: 'TransferTaskID'),
    (Name: 'ticketplans'; Schema: C_SCHEMA; ListProc: 'GetTicketPlansList';
     ItemProc: 'GetTicketPlansItem'; CrudProc: 'CrudTicketPlans'; KeyParam: 'TicketSaleID'),
    (Name: 'tourdaylocks'; Schema: C_SCHEMA; ListProc: 'GetTourDayLocksList';
     ItemProc: 'GetTourDayLocksItem'; CrudProc: 'CrudTourDayLocks'; KeyParam: 'TourDayLockID'),
    // Turların kontrol ekranları ve raporları (Sql\156_excursion_tour_reports.sql): @Type formu seçer. @ReportID 0
    // formun raporlarını, süzgeçlerini, kolonlarını ve seçim listelerini verir; > 0 raporun satırlarını (@Filters).
    (Name: 'tourreportcenter'; Schema: C_SCHEMA; ListProc: 'GetTourReportCenterList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'ReportID'));

class function TExcursionEntities.TryFind(const AName: string; out AInfo: TEntityInfo): Boolean;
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

class function TExcursionEntities.All: TArray<TEntityInfo>;
var
  LIndex: Integer;
begin
  SetLength(Result, Length(C_ENTITIES));
  for LIndex := Low(C_ENTITIES) to High(C_ENTITIES) do
    Result[LIndex - Low(C_ENTITIES)] := C_ENTITIES[LIndex];
end;

end.
