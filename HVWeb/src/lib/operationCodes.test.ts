import { describe, expect, it } from 'vitest';
import { operationTypeName, statusText } from './operationCodes';

describe('operationCodes', () => {
  it('tür numarasını adına çevirir, bilinmeyeni olduğu gibi bırakır', () => {
    expect(operationTypeName(1633)).toBe('Vehicle Types');
    expect(operationTypeName('1611')).toBe('Aircraft Brands');
    expect(operationTypeName(9999)).toBe('9999');
    expect(operationTypeName(null)).toBe('');
  });

  it('durum: 1 aktif, diğerleri pasif', () => {
    expect(statusText(1)).toBe('Active');
    expect(statusText(0)).toBe('Passive');
  });
});
