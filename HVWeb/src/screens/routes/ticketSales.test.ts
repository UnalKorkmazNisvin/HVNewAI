import { describe, expect, it } from 'vitest';
import {
  C_NO_SHOW_FIELDS,
  bookletsConfig,
  filterFields,
  firstFilter,
  formBody,
  isoDay,
  newBooklet,
  paxFields,
  priceRequest,
  roomRows,
  salesRequest,
  ticketActions,
  ticketFields,
  ticketState,
  ticketValues,
  totalsText,
  tourTotals,
} from './ticketSales';
import { displayText } from './cascade';

const C_LISTS = { tickets: [{ id: '101', name: 'A-1' }], hotels: [], rooms: null };
const sale = (AId: number, AMore = {}) => ({
  TicketSaleID: AId, ExcursionID: 1, ExcursionName: 'Boat', Adult: 2, Child: 1, Infant: 0, TotalPax: 3, Amount: 50.5, CurrencyCode: 'EUR',
  Status: 1, IsSettled: 0, IsDayLocked: 0, ...AMore,
});

describe('ticket lists', () => {
  it('opens on the sales of today and on the tours of today', () => {
    expect(firstFilter(0, '2026-05-01')).toEqual({ DateType: '2', DateFrom: '2026-05-01', DateTo: '2026-05-01' });
    expect(firstFilter(1, '2026-05-01').DateType).toBe('1');
    expect(isoDay(new Date(2026, 11, 31), 1)).toBe('2027-01-01');
  });

  it('asks for tickets, passengers, cancelled tickets and no shows', () => {
    const ask = (AType: number, ATab: 'tickets' | 'names' | 'cancelled' | 'noShows', AFilter = {}) => {
      const LFilter = { ...firstFilter(AType, '2026-05-01'), ...AFilter };
      return salesRequest(AType, ATab, filterFields(AType, [], LFilter), LFilter, 'TR');
    };
    expect(ask(0, 'tickets', { GuideID: '7', TicketCode: ' A-1 ' })).toEqual({
      Language: 'TR', View: 0, Status: 0, DateType: 2, DateFrom: '2026-05-01', DateTo: '2026-05-01', GuideID: 7, TicketCode: 'A-1',
    });
    expect(ask(1, 'tickets')).toMatchObject({ View: 0, Status: 1, DateType: 1 });
    expect(ask(1, 'names')).toMatchObject({ View: 6, Status: 1 });
    expect(ask(1, 'cancelled')).toMatchObject({ View: 0, Status: 3 });
    expect(ask(1, 'noShows')).toMatchObject({ View: 6, Status: 1, NoShow: 1 });
  });

  it('leaves cancelled tickets out of the totals', () => {
    const LRows = [sale(1), sale(2, { CurrencyCode: 'USD', Amount: 10 }), sale(3, { Status: 3 })];
    expect(totalsText(LRows, 'tickets', 'EN')).toBe('Tickets: 2 | 4 + 2 + 0 | 50.50 EUR | 10.00 USD');
    expect(totalsText([LRows[2]], 'cancelled', 'EN')).toBe('Tickets: 1 | 2 + 1 + 0 | 50.50 EUR');
    expect(totalsText(LRows, 'names', 'EN')).toBe('Passengers: 3');
  });

  it('counts a ticket once when the rows are passengers', () => {
    const LRows = [sale(1), sale(1), sale(2, { ExcursionID: 2, ExcursionName: 'City' })];
    expect(tourTotals(LRows, true)).toEqual([
      { ID: -1, Name: 'Total', Tickets: 2, Pax: 3 },
      { ID: 1, Name: 'Boat', Tickets: 1, Pax: 2 },
      { ID: 2, Name: 'City', Tickets: 1, Pax: 1 },
    ]);
    expect(tourTotals([sale(1), sale(2)], false)[0]).toMatchObject({ Tickets: 2, Pax: 6 });
  });

  it('does not change settled or locked tickets', () => {
    expect(ticketActions(sale(1))).toEqual({ canEdit: true, canActivate: false, canFree: true });
    expect(ticketActions(sale(1, { Status: 3 }))).toEqual({ canEdit: false, canActivate: true, canFree: true });
    for (const LRow of [sale(1, { IsSettled: 1 }), sale(1, { IsDayLocked: 1 }), undefined]) {
      expect(ticketActions(LRow)).toEqual({ canEdit: false, canActivate: false, canFree: false });
    }
    expect([sale(1), sale(1, { Status: 3 }), sale(1, { IsSettled: 1 }), sale(1, { IsDayLocked: 1 })].map(ticketState)).toEqual(['', 'Cancelled', 'Settled', 'Locked']);
  });
});

describe('ticket entry', () => {
  it('sends the price only for the manual selling type', () => {
    const LRow = sale(5, {
      GuideID: 7, TicketID: 101, HotelID: 21, OperatorID: 5, SellingID: 14185, PaymentID: 16418, CurrencyID: 30059, SoldDate: '2026-05-01',
      TourDate: '2026-05-02', ClientName: 'A', Voucher: '', RoomNumber: '', PickupTime: '', Provision: '', Notes: '',
    });
    const LValues = ticketValues(LRow, false, '', '');
    const body = (AValues: Record<string, string>) => {
      const LBody = formBody(ticketFields([], C_LISTS, AValues), AValues);
      return LBody.ok ? LBody.body : LBody;
    };
    expect(body(LValues)).toMatchObject({ SellingAmount: 50.5, CurrencyID: 30059, PickupTime: '', TicketID: 101 });
    const LNormal = body({ ...LValues, SellingID: '14184' });
    expect(LNormal).not.toHaveProperty('SellingAmount');
    expect(LNormal).not.toHaveProperty('CurrencyID');
    expect(body({ ...LValues, PickupTime: '25:00' })).toMatchObject({ ok: false, field: 'PickupTime' });
    expect(body({ ...LValues, HotelID: '0' })).toMatchObject({ ok: false, field: 'HotelID' });
  });

  it('starts a new ticket for the same clients without the ticket, the tour and the price', () => {
    const LValues = ticketValues(sale(5, { GuideID: 7, TicketID: 101, HotelID: 21, SellingID: 14185, ClientName: 'A' }), true, '2026-05-01', '2026-05-02');
    expect(LValues).toMatchObject({ GuideID: '7', HotelID: '21', ClientName: 'A', Adult: '2', SellingID: '14184', SoldDate: '2026-05-01', TourDate: '2026-05-02' });
    expect(LValues.TicketID).toBeUndefined();
    expect(LValues.ExcursionID).toBeUndefined();
  });

  it('asks the price with the sales date and the tour date', () => {
    expect(priceRequest({ ExcursionID: '1' })).toBeNull();
    expect(priceRequest({ ExcursionID: '1', HotelID: '2', OperatorID: '3', SellingID: '14184', Adult: '2', Child: '', SoldDate: '2026-05-01', TourDate: '2026-05-02' })).toEqual({
      View: 5, ExcursionID: 1, HotelID: 2, OperatorID: 3, SellingID: 14184, Adult: 2, Child: 0, DateFrom: '2026-05-01', DateTo: '2026-05-02',
    });
  });

  it('lists a room once', () => {
    expect(roomRows([{ BookingRoomID: 1, FullName: 'A' }, { BookingRoomID: 1, FullName: 'B' }, { BookingRoomID: 2, FullName: 'C' }]).map((R) => R.FullName)).toEqual(['A', 'C']);
  });

  it('sends 0 only where the list has an empty choice', () => {
    const LFields = paxFields([{ Kind: 'Title', ID: 13078, Name: 'Mr' }]);
    expect(formBody(LFields, { TitleID: '13078', LanguageID: '0', NationalityID: '0', BirthDate: '', Age: '40', FullName: 'A' })).toEqual({
      ok: true, body: { FullName: 'A', TitleID: 13078, Age: 40, LanguageID: 0, NationalityID: 0, Voucher: '', Phone: '', Email: '' },
    });
    expect(formBody(C_NO_SHOW_FIELDS, { IsNoShow: '0', AllPaxes: '1' })).toEqual({ ok: true, body: { IsNoShow: 0, AllPaxes: 1, NoShowNote: '' } });
  });
});

describe('ticket booklets', () => {
  it('proposes the next numbers of the guide', () => {
    expect(newBooklet({ Serial: 'A', NextNo: 1051 }, '2026-05-01')).toEqual({ Serial: 'A', FirstNo: '1051', LastNo: '1100', IssuedOn: '2026-05-01', Notes: '' });
  });

  it('reads the booklets of the guide and the tickets of the booklet', () => {
    const LConfig = bookletsConfig();
    expect(LConfig.listBody(0, [], 'TR')).toEqual({ Language: 'TR', View: 2 });
    expect(LConfig.listBody(1, [{ GuideID: 7 }], 'TR')).toEqual({ Language: 'TR', View: 0, GuideID: 7 });
    expect(LConfig.listBody(2, [{ GuideID: 7 }, { BookletID: 3 }], 'TR')).toEqual({ Language: 'TR', View: 1, BookletID: 3 });
    expect(LConfig.listBody(2, [{ GuideID: 7 }], 'TR')).toBeNull();
    const LStatus = LConfig.panes[2].columns[1];
    expect([0, 1, 3].map((S) => displayText({ Status: S }, LStatus))).toEqual(['Unused', 'Used', 'Cancelled']);
  });
});
