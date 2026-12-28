unit uBookingEntities;

interface

uses
  uEntityRepository;

type
  /// [booking] şemasının genel "entities" uçlarına kaydı; kalıp uContractEntities ile aynıdır. Listeler salt okunurdur:
  /// rezervasyon tek satırlık bir kayıt değildir, "bookings" uçlarından (BookingService) okunur ve yazılır.
  TBookingEntities = class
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
  C_SCHEMA = 'booking';

  C_ENTITIES: array[0..4] of TEntityInfo = (
    // Satır başına bir oda (form 10292; Sql\131_booking_service.sql). En az bir seçici süzgeç zorunludur, yoksa 400.
    (Name: 'bookings'; Schema: C_SCHEMA; ListProc: 'GetBookingsList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'BookingID'),
    // Rezervasyonun geçmişi; @BookingID süzgeciyle okunur.
    (Name: 'bookingchanges'; Schema: C_SCHEMA; ListProc: 'GetBookingChangesList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'BookingID'),
    // Ekranların seçim listeleri; @HotelID verilirse otelin odaları (Sql\132_booking_screens.sql).
    (Name: 'bookingchoices'; Schema: C_SCHEMA; ListProc: 'GetBookingChoicesList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'HotelID'),
    // Otel teyidinin iş listesi (form 10292; Sql\134_booking_confirmations.sql). Misafir bilgisi yoktur.
    (Name: 'bookingconfirmations'; Schema: C_SCHEMA; ListProc: 'GetConfirmationsList';
     ItemProc: ''; CrudProc: ''; KeyParam: 'HotelID'),
    // Kartın teyit geçmişi; @BookingID süzgeciyle okunur.
    (Name: 'bookingroomconfirmations'; Schema: C_SCHEMA; ListProc: 'GetBookingConfirmations';
     ItemProc: ''; CrudProc: ''; KeyParam: 'BookingID'));

class function TBookingEntities.TryFind(const AName: string; out AInfo: TEntityInfo): Boolean;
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

class function TBookingEntities.All: TArray<TEntityInfo>;
var
  LIndex: Integer;
begin
  SetLength(Result, Length(C_ENTITIES));
  for LIndex := Low(C_ENTITIES) to High(C_ENTITIES) do
    Result[LIndex - Low(C_ENTITIES)] := C_ENTITIES[LIndex];
end;

end.
