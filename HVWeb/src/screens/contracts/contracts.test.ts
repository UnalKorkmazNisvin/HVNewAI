import { describe, expect, it } from 'vitest';
import { C_NO_FILTER, choiceName, contractFields, contractsRequest, limitText, parseChoices, rangeText, roomOf } from './contracts';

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
});
