unit uContractEntities;

interface

uses
  uEntityRepository;

type
  /// [contract] şemasındaki tabloların (kontratlar, revizyonlar, paylaşımlar, iptal koşulları, dönemler,
  /// odalar, fiyatlar, aksiyonlar) genel "entities" uçlarına kaydı. Kalıp uExcursionEntities ile aynıdır: tabloya
  /// özel servis ya da SQL metni yoktur; yordamın parametreleri veritabanından okunur. Yetki ve iş kuralları yordamların içindedir.
  TContractEntities = class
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
  C_SCHEMA = 'contract';

  // Otel kontratları (Sql\093_contract_contracts.sql; form 10240, okumada 10239 da yeter). Alt tablolar @ContractID
  // süzgeciyle okunur. Kontrat girişi eski sistemdeyken (SystemParameters 'ContractEntryOpen' = 0) kayıt 422 döner.
  C_ENTITIES: array[0..32] of TEntityInfo = (
    // Liste @View 1 ile seçim listelerini verir; CREATE ilk fiyatı ve varsayılan paylaşımları da ekler.
    (Name: 'contracts'; Schema: C_SCHEMA; ListProc: 'GetContractsList';
     ItemProc: 'GetContractsItem'; CrudProc: 'CrudContracts'; KeyParam: 'ContractID'),
    (Name: 'contractrevisions'; Schema: C_SCHEMA; ListProc: 'GetContractRevisionsList';
     ItemProc: ''; CrudProc: 'CrudContractRevisions'; KeyParam: 'RevisionID'),
    (Name: 'contractshares'; Schema: C_SCHEMA; ListProc: 'GetContractSharesList';
     ItemProc: ''; CrudProc: 'CrudContractShares'; KeyParam: 'ShareID'),
    (Name: 'contractcancellations'; Schema: C_SCHEMA; ListProc: 'GetContractCancellationsList';
     ItemProc: ''; CrudProc: 'CrudContractCancellations'; KeyParam: 'CancellationID'),
    // Dönemler (form 10242) ve odalar (form 10241); Sql\096_contract_rooms.sql. Kombinasyonlar @ContractRoomID
    // ile okunur; kombinasyonların ve operatör paylarının satırları sunucuda oluşur, istemciden yalnızca UPDATE edilir.
    (Name: 'contractperiods'; Schema: C_SCHEMA; ListProc: 'GetContractPeriodsList';
     ItemProc: ''; CrudProc: 'CrudContractPeriods'; KeyParam: 'PeriodID'),
    (Name: 'contractrooms'; Schema: C_SCHEMA; ListProc: 'GetContractRoomsList';
     ItemProc: ''; CrudProc: 'CrudContractRooms'; KeyParam: 'ContractRoomID'),
    (Name: 'contractroompaxes'; Schema: C_SCHEMA; ListProc: 'GetContractRoomPaxesList';
     ItemProc: ''; CrudProc: 'CrudContractRoomPaxes'; KeyParam: 'ContractPaxID'),
    (Name: 'contractroomshares'; Schema: C_SCHEMA; ListProc: 'GetContractRoomSharesList';
     ItemProc: ''; CrudProc: 'CrudContractRoomShares'; KeyParam: 'RoomShareID'),
    // Fiyatlar (form 10243; Sql\099_contract_rates.sql). contractrates oda x dönem birim fiyatıdır; contractratepaxes
    // seçili odanın kombinasyon x dönem fiyatlarını hesaplayıp verir, kayıt yalnızca istisnayı
    // (çarpan, elle fiyat) yazar.
    (Name: 'contractrates'; Schema: C_SCHEMA; ListProc: 'GetContractRatesList';
     ItemProc: ''; CrudProc: 'CrudContractRates'; KeyParam: 'RateID'),
    (Name: 'contractratepaxes'; Schema: C_SCHEMA; ListProc: 'GetContractRatePaxesList';
     ItemProc: ''; CrudProc: 'CrudContractRatePaxes'; KeyParam: 'RatePaxID'),
    // Aksiyonlar (form 10244, Special Offer için 10245; Sql\102_contract_actions.sql). Alt tablolar @ActionID ile
    // okunur; oda ve operatör listeleri kontratın bütün satırlarını verir, dahil olmayanın numarası 0'dır.
    (Name: 'contractactions'; Schema: C_SCHEMA; ListProc: 'GetContractActionsList';
     ItemProc: ''; CrudProc: 'CrudContractActions'; KeyParam: 'ActionID'),
    (Name: 'contractactionrooms'; Schema: C_SCHEMA; ListProc: 'GetContractActionRoomsList';
     ItemProc: ''; CrudProc: 'CrudContractActionRooms'; KeyParam: 'ActionRoomID'),
    (Name: 'contractactionoperators'; Schema: C_SCHEMA; ListProc: 'GetContractActionOperatorsList';
     ItemProc: ''; CrudProc: 'CrudContractActionOperators'; KeyParam: 'ActionOperatorID'),
    (Name: 'contractactionpayments'; Schema: C_SCHEMA; ListProc: 'GetContractActionPaymentsList';
     ItemProc: ''; CrudProc: 'CrudContractActionPayments'; KeyParam: 'ActionPaymentID'),
    (Name: 'contractactioncombos'; Schema: C_SCHEMA; ListProc: 'GetContractActionCombosList';
     ItemProc: ''; CrudProc: 'CrudContractActionCombos'; KeyParam: 'ActionComboID'),
    // Kontenjan ve satış durumu (form 10247; Sql\107_contract_allotment_actions.sql). allotments gün x oda durumudur,
    // yalnızca işlemle (allotmentactions) değişir; allotmentactionitems UPDATE'i otelin stop sale yanıtıdır.
    (Name: 'allotments'; Schema: C_SCHEMA; ListProc: 'GetAllotmentsList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'ContractID'),
    (Name: 'allotmentactions'; Schema: C_SCHEMA; ListProc: 'GetAllotmentActionsList';
     ItemProc: ''; CrudProc: 'CrudAllotmentActions'; KeyParam: 'AllotmentActionID'),
    (Name: 'allotmentactionitems'; Schema: C_SCHEMA; ListProc: 'GetAllotmentActionItemsList';
     ItemProc: ''; CrudProc: 'CrudAllotmentActionItems'; KeyParam: 'AllotmentActionItemID'),
    (Name: 'allotmenthistory'; Schema: C_SCHEMA; ListProc: 'GetAllotmentHistoryList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'ContractID'),
    // Kontrat kopyalama (Sql\115_contract_copy.sql). Liste @ContractID kontratının @SeasonID sezonuna kopyası için
    // önerilen tarihleri verir; CREATE, @SourceContractID kontratından taslak bir kontrat açıp numarasını döndürür.
    (Name: 'contractcopies'; Schema: C_SCHEMA; ListProc: 'GetContractCopiesList';
     ItemProc: ''; CrudProc: 'CrudContractCopies'; KeyParam: 'ContractID'),
    // Silineni geri alma (Sql\116_contract_restore.sql). Liste silinen kontratları ve revizyonları verir; UPDATE,
    // @RevisionID 0 ise @ContractID kontratını, değilse onun o revizyonunu geri alır.
    (Name: 'deletedcontracts'; Schema: C_SCHEMA; ListProc: 'GetDeletedContractsList';
     ItemProc: ''; CrudProc: 'CrudDeletedContracts'; KeyParam: 'ContractID'),
    // Kontrat raporları (Sql\117_contract_reports.sql). @Report raporu seçer; 0 raporun ek seçim listelerini verir.
    (Name: 'contractreports'; Schema: C_SCHEMA; ListProc: 'GetContractReportsList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'ContractID'),
    // Fiyat sorgusu (Sql\118_contract_price_query.sql). @View: seçim listeleri, teklifler, geceler, aksiyonlar.
    (Name: 'pricequeries'; Schema: C_SCHEMA; ListProc: 'GetPriceQueriesList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'ContractID'),
    // Kontrat belgesinin satırları (Sql\119_contract_print.sql); belgeyi masaüstü yazar (uContractPrint).
    (Name: 'contractprints'; Schema: C_SCHEMA; ListProc: 'GetContractPrintsList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'ContractID'),
    // Yeni kontratın önerileri (Sql\120_contract_entry.sql): sezon, operatör, otel ve pazar kartlarından tek satır.
    (Name: 'contractdefaults'; Schema: C_SCHEMA; ListProc: 'GetContractDefaultsList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'ContractID'),
    // Kontrata eklenebilecek odalar (Sql\121_contract_room_entry.sql); ekleme contractrooms ile yapılır.
    (Name: 'contractroomcards'; Schema: C_SCHEMA; ListProc: 'GetContractRoomCardsList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'RoomID'),
    // Fiyat hücresinin geçmişi ve revizyonun ortalama fiyatları (Sql\122_contract_rate_history.sql).
    (Name: 'contractratehistory'; Schema: C_SCHEMA; ListProc: 'GetContractRateHistoryList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'ContractRoomID'),
    (Name: 'contractaveragerates'; Schema: C_SCHEMA; ListProc: 'GetContractAverageRatesList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'ContractRoomID'),
    // Yield notları (form 10247; Sql\124_contract_yield_notes.sql). RoomIDs ve OperatorIDs @ContractID kontratının
    // seçimidir; notun başka kontratlardaki satırlarına dokunulmaz.
    (Name: 'yieldnotes'; Schema: C_SCHEMA; ListProc: 'GetYieldNotesList';
     ItemProc: ''; CrudProc: 'CrudYieldNotes'; KeyParam: 'YieldNoteID'),
    // EDF & Giata Control (form 10249; Sql\146_contract_edf.sql): kontratların fiyatları (@View 1 seçim listeleri) ve
    // seçili fiyatın operatör için EDF XML'i (@Document: 1 kontrat, 2 min konaklama, 3 kontenjan).
    (Name: 'edfcontracts'; Schema: C_SCHEMA; ListProc: 'GetEdfContractsList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'RevisionID'),
    (Name: 'edfdocuments'; Schema: C_SCHEMA; ListProc: 'GetEdfDocumentsList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'RevisionID'),
    // Kontrat Raporları formu (10248; Sql\147_contract_report_center.sql). @ReportID 0 raporları, süzgeçlerini,
    // kolonlarını ve seçim listelerini verir; > 0 raporun satırlarını (@Filters JSON).
    (Name: 'contractreportcenter'; Schema: C_SCHEMA; ListProc: 'GetContractReportCenterList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'ReportID'),
    // Kontrat dashboard'unun özeti (Sql\149_contract_summary.sql): dönemlerin sayıları, durum dağılımları, başlıklar.
    (Name: 'contractsummary'; Schema: C_SCHEMA; ListProc: 'GetContractSummaryList';
     ItemProc: ''; CrudProc: ''; KeyParam: ''));

class function TContractEntities.TryFind(const AName: string; out AInfo: TEntityInfo): Boolean;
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

class function TContractEntities.All: TArray<TEntityInfo>;
var
  LIndex: Integer;
begin
  SetLength(Result, Length(C_ENTITIES));
  for LIndex := Low(C_ENTITIES) to High(C_ENTITIES) do
    Result[LIndex - Low(C_ENTITIES)] := C_ENTITIES[LIndex];
end;

end.
