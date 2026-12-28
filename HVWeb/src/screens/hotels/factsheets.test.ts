import { describe, expect, it } from 'vitest';
import { C_HEADER_FIELDS, C_ITEM_FIELDS, C_ROOM_FIELDS, applySeason, featuresOf, fileNameOf, initialRowKeys, invalidFields, invalidMessage, isPdf, itemSummary, openProposal, parseChoices, parseFactsheets, proposalGroups, roomsDiffer, shortFileName, similarName, toBody, toForm, toggleRoom } from './factsheets';

const C_SEASONS = [
  { id: 1, name: 'S2027', section: 0, dateFrom: '2027-03-01', dateTo: '2027-10-31' },
  { id: 2, name: 'W2027', section: 0, dateFrom: '2027-11-01', dateTo: '2028-02-29' },
];

describe('factsheets', () => {
  it('parses the list and the choices', () => {
    expect(parseFactsheets([{ FactsheetID: 5, HotelName: 'Sea', SeasonCode: 'S2027', DateFrom: '2027-04-01', DateTo: '2027-10-31', Status: 2, ItemCount: 3 }])[0]).toMatchObject({ id: 5, hotelName: 'Sea', status: 2, itemCount: 3, fileCount: 0 });
    const LChoices = parseChoices([{ Kind: 'Season', ID: 1, Name: 'S2027' }, { Kind: 'Feature', ID: 9, Name: 'Sauna', Section: 5 }]);
    expect(LChoices.seasons).toHaveLength(1);
    expect(featuresOf(LChoices.features, 5).own[0].name).toBe('Sauna');
    expect(featuresOf(LChoices.features, 4)).toMatchObject({ own: [], other: [{ id: 9 }] });
  });

  it('sends empty numbers, times and dates as null and accepts a decimal comma', () => {
    const LForm = { ...toForm({ Section: 4, FeatureID: 7, Area: 12.5, DateFrom: '2027-04-01T00:00:00' }, C_ITEM_FIELDS), DepthTo: '1,45', AgeFrom: '4' };
    expect(LForm).toMatchObject({ Section: '4', Area: '12.5', DateFrom: '2027-04-01', FeeType: '0', Quantity: '' });
    expect(toBody(LForm, C_ITEM_FIELDS)).toMatchObject({ Section: 4, Area: 12.5, DepthTo: 1.45, AgeFrom: 4, Quantity: null, TimeFrom: null, DateTo: null, Condition: '', Order: null });
  });

  it('refuses a number that can be read in two ways and keeps a saved one', () => {
    const LForm = toForm({ Area: 1.125 }, C_ITEM_FIELDS);
    expect(invalidFields(LForm, C_ITEM_FIELDS)).toEqual([]);
    expect(toBody(LForm, C_ITEM_FIELDS).Area).toBe(1.125);
    const LTyped = { ...LForm, Area: '1.500' };
    expect(invalidFields(LTyped, C_ITEM_FIELDS)).toEqual(['Area']);
    expect(invalidMessage(LTyped, ['Area'], C_ITEM_FIELDS)).toContain('Write 1500 or 1.5000');
    expect(invalidMessage({ Quantity: '1.500' }, ['Quantity'], C_ITEM_FIELDS)).toBe('Check the marked fields.');
  });

  it('reports badly formatted fields', () => {
    expect(invalidFields({ Quantity: '1.5', Area: '3,5', TimeFrom: '25:00', TimeTo: '09:30' }, C_ITEM_FIELDS)).toEqual(['Quantity', 'TimeFrom']);
    expect(invalidFields({ RoomCount: '-1' }, C_ROOM_FIELDS)).toEqual(['RoomCount']);
  });

  it('fills the validity period from the season but keeps a typed period', () => {
    const LEmpty = toForm({}, C_HEADER_FIELDS);
    const LFirst = applySeason(LEmpty, '1', C_SEASONS);
    expect(LFirst).toMatchObject({ SeasonID: '1', DateFrom: '2027-03-01', DateTo: '2027-10-31' });
    expect(applySeason(LFirst, '2', C_SEASONS)).toMatchObject({ SeasonID: '2', DateFrom: '2027-11-01' });
    expect(applySeason({ ...LFirst, DateFrom: '2027-04-15' }, '2', C_SEASONS)).toMatchObject({ SeasonID: '2', DateFrom: '2027-04-15', DateTo: '2027-10-31' });
  });

  it('summarizes, matches rooms and compares room counts', () => {
    expect(itemSummary({ Quantity: 2, TimeFrom: '10:00', TimeTo: '02:00', DepthFrom: 1.4, DepthTo: 1.4, AgeFrom: 4, AgeTo: 12, Condition: 'Summer only' })).toBe('× 2 · 10:00–02:00 · ↕ 1.4 m · (4–12) · Summer only');
    expect(itemSummary({})).toBe('');
    expect(toggleRoom('3,5', 5)).toBe('3');
    expect(toggleRoom('', 5)).toBe('5');
    expect(roomsDiffer(508, 475)).toBe(true);
    expect(roomsDiffer(508, 0)).toBe(false);
    expect(shortFileName(`${'x'.repeat(100)}.pdf`)).toBe(`${'x'.repeat(76)}.pdf`);
    expect(fileNameOf('31163/fact.pdf')).toBe('fact.pdf');
  });

  it('shows only an open suggestion and groups its rows', () => {
    expect(openProposal([])).toBeNull();
    expect(openProposal([{ ProposalID: 3, Status: 4 }, { ProposalID: 2, Status: 3 }])).toBeNull();
    expect(openProposal([{ ProposalID: 3, Status: 2, DocumentHotel: 'Sea', RowVersion: 77 }])).toMatchObject({ id: 3, status: 2, documentHotel: 'Sea', documentSeason: '', seasonDiffers: false, rowVersion: 77 });
    expect(openProposal([{ ProposalID: 4, Status: 2, DocumentSeason: 'Summer 2026', SeasonDiffers: 1 }])).toMatchObject({ documentSeason: 'Summer 2026', seasonDiffers: true });
    const LRows = [
      { RowKey: 'H2', Kind: 'Header', ItemName: 'TotalRooms', Section: 0, Selected: 1 },
      { RowKey: 'I0', Kind: 'Item', Section: 4, Selected: 0 },
      { RowKey: 'I1', Kind: 'Item', Section: 7, Selected: 1 },
    ];
    expect(proposalGroups(LRows).map((G) => G.text)).toEqual(['FactSheet', 'Pools and Beach', 'Activities']);
    expect([...initialRowKeys(LRows)]).toEqual(['H2', 'I1']);
    expect([similarName({ SimilarName: 'Mini-bar' }), similarName({})]).toEqual(['Mini-bar', '']);
    expect(isPdf('31163/Fact.PDF')).toBe(true);
    expect(isPdf('fact.docx')).toBe(false);
  });
});
