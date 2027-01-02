import { describe, expect, it } from 'vitest';
import { C_NO_FILTER, actionAmountText, actionRuleText, addMonths, choiceName, comboText, contractFields, contractsRequest, currentSeasonId, firstMonth, limitText, monthDays, parseChoices, paymentText, priceTable, priceText, rangeText, ratePaxText, rateText, roomOf, yieldRows, yieldState } from './contracts';

const C_CHOICES = parseChoices([
  { Kind: 'Usage', ID: 13806, Name: 'Buying' },
  { Kind: 'Usage', ID: 13807, Name: 'Selling' },
  { Kind: 'PaymentDay', ID: 13919, Name: 'Check Out' },
  { Kind: 'Status', ID: 1, Name: 'Published' },
]);

describe('contracts', () => {
  it('groups the choices by kind and keeps the server order', () => {
    expect(C_CHOICES.get('Usage')?.map((C) => C.id)).toEqual([13806, 13807]);
    expect(choiceName(C_CHOICES, 'Status', 1)).toBe('Published');
  });

  it('shows the number of a record that is not in the choices', () => {
    expect(choiceName(C_CHOICES, 'Season', 77)).toBe('#77');
    expect(choiceName(C_CHOICES, 'Season', 0)).toBe('');
  });

  it('opens with the season that ends first, not with the one that covers all years', () => {
    const LChoices = parseChoices([
      { Kind: 'Season', ID: 9, Name: 'S9999', DateTo: '2099-12-31' },
      { Kind: 'Season', ID: 3, Name: 'S2027', DateTo: '2027-10-31' },
      { Kind: 'Season', ID: 2, Name: 'W2026', DateTo: '2027-03-31' },
      { Kind: 'Season', ID: 1, Name: 'S2026', DateTo: '2026-10-31' },
    ]);
    expect(currentSeasonId(LChoices, '2026-12-27')).toBe(2);
    expect(currentSeasonId(LChoices, '2027-03-31')).toBe(2);
    expect(currentSeasonId(LChoices, '2027-04-01')).toBe(3);
    expect(currentSeasonId(LChoices, '2100-01-01')).toBe(0);
    expect(currentSeasonId(C_CHOICES, '2026-12-27')).toBe(0);
  });

  it('sends the filters and the page to the server', () => {
    expect(contractsRequest('TR', { ...C_NO_FILTER, search: ' sea ', seasonId: 5, status: 1 }, 3)).toEqual({
      Language: 'TR', SeasonID: 5, OperatorID: 0, UsageID: 0, Status: 1, Search: 'sea', Page: 3, PageSize: 100,
    });
  });

  it('writes the shown range', () => {
    expect(rangeText(2, 100, 2764)).toBe('101 - 200 / 2764');
    expect(rangeText(28, 64, 2764)).toBe('2701 - 2764 / 2764');
    expect(rangeText(1, 0, 0)).toBe('0');
  });

  it('writes the capacity limits', () => {
    expect(limitText(1, 3)).toBe('1 - 3');
    expect(limitText(0, 0)).toBe('0');
    expect(limitText(2, 2)).toBe('2');
  });

  it('keeps the same room when the revision changes', () => {
    const LRooms = [{ ContractRoomID: 10, RoomID: 1 }, { ContractRoomID: 11, RoomID: 2 }];
    expect(roomOf(LRooms, 2)?.ContractRoomID).toBe(11);
    expect(roomOf(LRooms, 9)?.ContractRoomID).toBe(10);
    expect(roomOf([], 2)).toBeUndefined();
  });

  it('builds the contract fields; zero means not specified', () => {
    const LFields = contractFields({ HotelName: 'Sea', UsageID: 13807, BuyingContractID: 0, HotelSignedBy: 'A', HotelSignedByEx: 'B', PaymentDay: 14, PaymentDayID: 13919, MinStay: 0, IsExporting: 1, IsShareable: 0 }, C_CHOICES);
    const value = (ALabel: string) => LFields.find((F) => F.label === ALabel)?.value;
    expect(value('Usage')).toBe('Selling');
    expect(value('Buying Contract')).toBe('');
    expect(value('Signed for the Hotel By')).toBe('A / B');
    expect(value('Payment Day')).toBe('14 | Check Out');
    expect(value('Minimum Stay')).toBe('');
    expect(value('Exportable')).toBe('Yes');
    expect(value('Shareable')).toBe('No');
  });

  it('writes prices with two decimals, the third only when it is needed', () => {
    expect([priceText(120), priceText(63.125), priceText(null)]).toEqual(['120.00', '63.125', '0.00']);
    expect(rateText({ UnitRate: 125, BaseFormula: '*1.25', IsOwnFormula: 1 })).toBe('125.00 (*1.25)');
    expect(rateText({ UnitRate: 125, BaseFormula: '*1.25', IsOwnFormula: 0 })).toBe('125.00');
  });

  it('writes the amount and the condition of an action', () => {
    const LChoices = parseChoices([{ Kind: 'ActionRelation', ID: 13982, Name: 'Between' }, { Kind: 'Board', ID: 100502, Name: 'UAI' }]);
    expect(actionAmountText({ AmountTypeID: 14041, Amount: 15, ChildAmount: 0 })).toBe('15.00 %');
    expect(actionAmountText({ AmountTypeID: 14040, Amount: 7.5, ChildAmount: 3.5 })).toBe('7.50 + 3.50');
    expect(actionRuleText({ RelationID: 13982, DayAgeMin: 7, DayAgeMax: 10 }, LChoices)).toBe('Between | 7 - 10');
    expect(actionRuleText({ BoardID: 100502, DayAgeMax: 5 }, LChoices)).toBe('UAI | >= 5');
    expect(actionRuleText({ StayPay: '[{"Stay":7,"Pay":6},{"Stay":14,"Pay":12}]' }, LChoices)).toBe('7/6, 14/12');
    expect(actionRuleText({ StayPay: 'x' }, LChoices)).toBe('');
  });

  it('writes the payment of the operator for its side', () => {
    const LPayments = [{ OperatorID: 5, IsBuying: 1, PaymentRate: 30, PaymentDate: '2026-12-31' }, { OperatorID: 5, IsBuying: 0, PaymentRate: 100, PaymentDate: '' }];
    expect(paymentText(LPayments, 5, 1)).toBe('30.00 % | 31.12.2026');
    expect(paymentText(LPayments, 5, 0)).toBe('100.00 %');
    expect(paymentText(LPayments, 6, 0)).toBe('');
  });

  it('opens the month of today inside the contract and walks over the year end', () => {
    expect(firstMonth('2026-07-15', '2026-04-01', '2026-10-31')).toBe('2026-07');
    expect(firstMonth('2026-01-15', '2026-04-01', '2026-10-31')).toBe('2026-04');
    expect(firstMonth('2027-01-15', '2026-04-01', '2026-10-31')).toBe('2026-10');
    expect([addMonths('2026-12', 1), addMonths('2026-01', -1)]).toEqual(['2027-01', '2025-12']);
    expect([monthDays('2028-02').length, monthDays('2026-07')[30]]).toEqual([29, '2026-07-31']);
  });

  it('turns the days into rooms and marks the closed and the full ones', () => {
    const day = (ARoomID: number, ADay: string, AFree = 5) => ({ RoomID: ARoomID, RoomName: 'Std', ContractCode: 'S', StayDate: `2026-07-${ADay}`, Free: AFree });
    const LRows = yieldRows([day(9, '01'), day(9, '02'), day(4, '01')]);
    expect(LRows.map((R) => [R.roomId, R.title, R.days.size])).toEqual([[9, 'S | Std', 2], [4, 'S | Std', 1]]);
    expect(yieldState({ Free: 5, ContractFree: 5, IsStopped: 1 })).toBe('stopped');
    expect(yieldState({ Free: 99, ContractFree: 0, IsStopped: 0 })).toBe('full');
    expect(yieldState({ Free: 99, ContractFree: 2, IsStopped: 0 })).toBe('open');
  });

  it('marks own multipliers and typed prices', () => {
    const LRow = { TotalRate: 225, AdultRate: 150, ChildRate: 75, IsOwnMultiply: 1, IsManual: 0 };
    expect(ratePaxText(LRow)).toBe('225.00 (150.00 + 75.00) *');
    expect(ratePaxText({ ...LRow, IsManual: 1 })).toBe('225.00 (150.00 + 75.00) !');
    expect(comboText({ Adult: 2, Child: 1, ChildText: '0-6.99 %50' })).toBe('2 + 1 | 0-6.99 %50');
    expect(comboText({ Adult: 1, Child: 0, ChildText: '' })).toBe('1');
    expect(ratePaxText({ TotalRate: 150, AdultRate: 150, ChildRate: 0 })).toBe('150.00');
  });

  it('turns the price rows into rooms x periods', () => {
    const row = (AContractRoomID: number, APeriodID: number) => ({ ContractRoomID: AContractRoomID, PeriodID: APeriodID, Code: 'A', DateFrom: '2026-04-01', DateTo: '2026-04-30' });
    const LTable = priceTable([row(7, 1), row(7, 2), row(3, 1)], 'ContractRoomID', [
      { PeriodID: 2, MainPeriodID: 0, DateFrom: '2026-06-05', DateTo: '2026-06-06' },
      { PeriodID: 3, MainPeriodID: 2, DateFrom: '2026-06-10', DateTo: '2026-06-13' },
    ]);
    expect(LTable.periods.map((P) => P.id)).toEqual([1, 2]);
    expect(LTable.periods.map((P) => P.title)).toEqual(['A | 01.04 - 30.04', 'A | 05.06 - 06.06 / 10.06 - 13.06']);
    expect(LTable.periods[1]?.lines).toEqual(['A | 05.06 - 06.06', '10.06 - 13.06']);
    expect(LTable.rows.map((R) => [R.id, R.cells.size])).toEqual([[7, 2], [3, 1]]);
  });
});
