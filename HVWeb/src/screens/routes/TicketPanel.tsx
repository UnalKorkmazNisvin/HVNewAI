import { useEffect, useMemo, useRef, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow, type ListRequest } from '../../api/entities';
import { cellText, num } from './cascade';
import { RecordFormPanel } from './RecordFormPanel';
import {
  C_ENTITY_SALES,
  C_SELLING_FREE,
  C_SELLING_MANUAL,
  C_VIEW_HOTELS,
  C_VIEW_ROOMS,
  C_VIEW_TICKETS,
  amountText,
  isoDay,
  priceRequest,
  roomName,
  roomRows,
  ticketFields,
  ticketValues,
  type FormValues,
  type Option,
} from './ticketSales';

interface TicketPanelProps {
  /** edit: AItem değiştirilir; same: AItem'in misafirlerine yeni bilet; new: boş bilet. */
  mode: 'new' | 'edit' | 'same';
  item: EntityRow | undefined;
  choices: EntityRow[];
  listLanguage: string;
  onSaved(AId: number): void;
  onClose(): void;
}

/**
 * Bilet girişi (masaüstü TfrmTicketEdit): rehber seçilince boş biletleri ve o gün misafiri olan otelleri, otel
 * seçilince oteldeki misafirleri okunur. Fiyatı kaydederken sunucu yazar; paneldeki tutar bilgidir.
 */
export function TicketPanel({ mode, item, choices, listLanguage, onSaved, onClose }: TicketPanelProps) {
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const LRow = mode === 'new' ? undefined : item;
  const [values, setValues] = useState<FormValues>(() => ticketValues(LRow, mode !== 'edit', isoDay(new Date()), isoDay(new Date(), 1)));
  const [tickets, setTickets] = useState<Option[]>([]);
  const [hotels, setHotels] = useState<Option[]>([]);
  const [rooms, setRooms] = useState<EntityRow[]>([]);
  const [price, setPrice] = useState<EntityRow | null>(null);
  const [pending, setPending] = useState(0);
  const [error, setError] = useState('');
  // Alış saati yalnızca tur ya da otel değişince önerilir; elle yazılan saat ezilmez.
  const pickupWanted = useRef(false);
  const { GuideID, HotelID, SoldDate } = values;

  // Panelin listeleri aynı yoldan okunur; alan yeniden değişirse eski yanıt uygulanmaz.
  function read(ABody: ListRequest | null, AApply: (ARows: EntityRow[]) => void) {
    if (!ABody) return undefined;
    const LAbort = new AbortController();
    setPending((N) => N + 1);
    api
      .list(C_ENTITY_SALES, ABody, LAbort.signal)
      .then((R) => !LAbort.signal.aborted && AApply(R.items))
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(E instanceof ApiError ? E.message : 'The list could not be loaded.');
      })
      .finally(() => setPending((N) => N - 1));
    return () => LAbort.abort();
  }

  useEffect(() => {
    const LOwn: Option[] = mode === 'edit' && item && cellText(item, 'GuideID') === GuideID ? [{ id: cellText(item, 'TicketID'), name: cellText(item, 'TicketCode') }] : [];
    setTickets(LOwn);
    return read(Number(GuideID) ? { View: C_VIEW_TICKETS, GuideID: Number(GuideID) } : null, (ARows) => {
      const LAll = [...LOwn, ...ARows.map((R) => ({ id: cellText(R, 'TicketID'), name: cellText(R, 'TicketCode') }))];
      setTickets(LAll);
      setError(LAll.length === 0 ? 'The guide has no unused ticket.' : '');
      setValues((V) => (LAll.some((T) => T.id === V.TicketID) ? V : { ...V, TicketID: LAll[0]?.id ?? '' }));
    });
  }, [api, GuideID, mode, item]);

  useEffect(() => {
    setHotels([]);
    return read(
      Number(GuideID) && SoldDate ? { Language: listLanguage, View: C_VIEW_HOTELS, GuideID: Number(GuideID), DateFrom: SoldDate } : null,
      (ARows) => setHotels(ARows.map((R) => ({ id: cellText(R, 'HotelID'), name: `${cellText(R, 'HotelName')} (${cellText(R, 'Guests')})` }))),
    );
  }, [api, GuideID, SoldDate, listLanguage]);

  useEffect(() => {
    if (mode !== 'new') return undefined;
    setRooms([]);
    setValues((V) => ({ ...V, BookingRoomID: '' }));
    return read(
      Number(HotelID) && SoldDate ? { View: C_VIEW_ROOMS, HotelID: Number(HotelID), GuideID: Number(GuideID) || 0, DateFrom: SoldDate } : null,
      (ARows) => setRooms(roomRows(ARows)),
    );
  }, [api, mode, HotelID, GuideID, SoldDate]);

  const LPriceKey = JSON.stringify(priceRequest(values));
  useEffect(() => {
    setPrice(null);
    return read(JSON.parse(LPriceKey) as ListRequest | null, (ARows) => {
      setPrice(ARows[0] ?? {});
      const LPickup = ARows[0] ? cellText(ARows[0], 'PickupTime') : '';
      if (pickupWanted.current && LPickup) setValues((V) => ({ ...V, PickupTime: LPickup }));
      pickupWanted.current = false;
    });
  }, [api, LPriceKey]);

  function change(AField: string, AValue: string) {
    if (AField === 'ExcursionID' || AField === 'HotelID') pickupWanted.current = true;
    const LRoom = AField === 'BookingRoomID' ? rooms.find((R) => cellText(R, 'BookingRoomID') === AValue) : undefined;
    const LCopied = LRoom
      ? { ClientName: cellText(LRoom, 'FullName'), ...Object.fromEntries(['OperatorID', 'Voucher', 'Adult', 'Child', 'Infant'].map((F) => [F, cellText(LRoom, F)])) }
      : {};
    setValues((V) => ({ ...V, ...(AField === 'GuideID' ? { TicketID: '' } : {}), ...LCopied, [AField]: AValue }));
  }

  // Metinler sistem mesajlarıyla (21314, 23318) aynıdır; çeviri İngilizce metinle bulunur.
  function warning(ABody: EntityRow): string {
    if (!ABody.RoomNumber) return 'Room number did not entered, do you want to proceed?';
    return ABody.PickupTime ? '' : 'The pickup time is not entered, will you continue?';
  }

  // Elle ve ücretsiz satışta tutar kontrattan gelmez.
  const LFromContract = values.SellingID !== C_SELLING_MANUAL && values.SellingID !== C_SELLING_FREE && Number(values.OperatorID) > 0;
  const LPriceText = !price || !LFromContract
    ? ''
    : num(price, 'ContractID') > 0
      ? `Amount: ${amountText(num(price, 'Amount'), listLanguage)} ${cellText(price, 'CurrencyCode')}`
      : 'No price was found for this tour on these dates.';

  return (
    <RecordFormPanel
      title={mode === 'edit' ? 'Ticket' : mode === 'same' ? 'Same Clients' : 'New Ticket'}
      subtitle={item && mode !== 'new' ? cellText(item, 'TicketCode') : 'New'}
      entity={C_ENTITY_SALES}
      id={mode === 'edit' ? num(item, 'TicketSaleID') : 0}
      fields={ticketFields(choices, { tickets, hotels, rooms: mode === 'new' ? rooms.map((R) => ({ id: cellText(R, 'BookingRoomID'), name: roomName(R) })) : null }, values)}
      values={values}
      onChange={change}
      extra={mode === 'edit' ? { RowVersion: item?.RowVersion } : mode === 'same' ? { SourceID: num(item, 'TicketSaleID') } : undefined}
      warning={warning}
      loading={pending > 0}
      note={
        <>
          {LPriceText && <p role="status"><strong>{LPriceText}</strong></p>}
          {error && <div className="alert alert-critical" role="alert">{error}</div>}
        </>
      }
      onSaved={onSaved}
      onClose={onClose}
    />
  );
}
