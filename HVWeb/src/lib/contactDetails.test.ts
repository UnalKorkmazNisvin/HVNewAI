import { describe, expect, it } from 'vitest';
import { contactJson, contactState, mirrorValues, parseTitles } from './contactDetails';

const C_TITLES = parseTitles([
  { CommonID: 11, NameEN: 'Contract signature', Level: 1, Status: 1 },
  { CommonID: 12, NameEN: 'Reservation', NameUser: 'Rezervasyon', Level: 1, Status: 1 },
  { CommonID: 13, NameEN: 'Old title', Level: 0, Status: 1 },
  { CommonID: 14, NameEN: 'Passive', Level: 1, Status: 0 },
]);

const C_JSON = JSON.stringify({
  commonaddress: { address: 'ZIEGELSTRASSE 8', city: 'OFFENBACH', latitude: 0, email: { main: 'a@b.de', einvoice: 'x@y' }, extra: 'keep' },
  contactnames: [{ title: '13', order: 1, name: 'Hans', email: '', phone: '', other: '' }, { title: '12', order: 2, name: '', email: '', phone: '', other: '' }],
  legacy: 1,
});

describe('contactDetails', () => {
  it('reads address fields and rows (standard titles, then filled other titles)', () => {
    const LState = contactState(C_JSON, C_TITLES);
    expect(LState.address.address).toBe('ZIEGELSTRASSE 8');
    expect(LState.address.latitude).toBe('0');
    expect(LState.address.email).toBe('a@b.de');
    expect(LState.rows.map((R) => R.title)).toEqual(['Contract signature', 'Rezervasyon', 'Old title']);
    expect(LState.rows[2].name).toBe('Hans');
  });

  it('writes changes and keeps unknown keys, numbers and row order', () => {
    const LState = contactState(C_JSON, C_TITLES);
    LState.address.einvoice = 'inv@b.de';
    LState.rows[0].name = 'Anna';
    LState.rows[1].email = 'res@b.de';
    const LRoot = JSON.parse(contactJson(C_JSON, LState));
    expect(LRoot.legacy).toBe(1);
    expect(LRoot.commonaddress.extra).toBe('keep');
    expect(LRoot.commonaddress.latitude).toBe(0);
    expect(LRoot.commonaddress.email).toMatchObject({ main: 'a@b.de', eInvoice: 'inv@b.de', einvoice: 'inv@b.de' });
    expect(LRoot.contactnames.map((C: { title: string }) => C.title)).toEqual(['13', '12', '11']);
    expect(LRoot.contactnames[1].email).toBe('res@b.de');
    expect(LRoot.contactnames[2]).toMatchObject({ title: '11', order: 1, name: 'Anna' });
  });

  it.each([
    ['shows and keeps the old key when the new one is empty', { eInvoice: '', einvoice: 'old@b.de' }, undefined, 'old@b.de', { eInvoice: 'old@b.de', einvoice: 'old@b.de' }],
    ['prefers the new key and leaves a different old one', { eInvoice: 'new@b.de', einvoice: 'old@b.de' }, undefined, 'new@b.de', { eInvoice: 'new@b.de', einvoice: 'old@b.de' }],
    ['clears both keys when the user empties the field', { eInvoice: '', einvoice: 'old@b.de' }, '', 'old@b.de', { eInvoice: '', einvoice: '' }],
    ['does not add the old key', { eInvoice: 'new@b.de' }, 'x@b.de', 'new@b.de', { eInvoice: 'x@b.de' }],
  ])('e-invoice address: %s', (_, AEmail, ATyped, AShown, ASaved) => {
    const LJson = JSON.stringify({ commonaddress: { email: AEmail } });
    const LState = contactState(LJson, C_TITLES);
    expect(LState.address.einvoice).toBe(AShown);
    if (ATyped !== undefined) LState.address.einvoice = ATyped;
    const { eInvoice, einvoice } = JSON.parse(contactJson(LJson, LState)).commonaddress.email;
    expect({ eInvoice, einvoice }).toEqual(ASaved);
  });

  it('starts empty for a new record', () => {
    const LState = contactState('', C_TITLES);
    expect(LState.rows).toHaveLength(2);
    expect(JSON.parse(contactJson('', LState)).commonaddress.address).toBe('');
  });

  it('maps contact fields to the card columns the server writes', () => {
    const LState = contactState(C_JSON, C_TITLES);
    LState.address.taxno = ' 123 ';
    expect(mirrorValues('operators', LState)).toEqual({ TaxCode: '123', TaxName: '', EInvMail: 'x@y' });
    expect(mirrorValues('Compania', LState)).toMatchObject({ PostalAddress: 'ZIEGELSTRASSE 8', Email: 'a@b.de', EInvoiceEmail: 'x@y' });
    expect(mirrorValues('rooms', LState)).toEqual({});
  });
});
