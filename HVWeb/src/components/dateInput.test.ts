// @vitest-environment jsdom
import { act, createElement, useState } from 'react';
import { createRoot, type Root } from 'react-dom/client';
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { DateInput, DateTimeInput } from './DateInput';

(globalThis as { IS_REACT_ACT_ENVIRONMENT?: boolean }).IS_REACT_ACT_ENVIRONMENT = true;

let host: HTMLDivElement;
let root: Root;
let saved = '';

function Host({ first, time }: { first: string; time: boolean }) {
  const [value, setValue] = useState(first);
  saved = value;
  return createElement(time ? DateTimeInput : DateInput, { value, onChange: setValue });
}

const show = (first: string, time = false) => act(() => root.render(createElement(Host, { first, time })));
const inputs = () => [...host.querySelectorAll('input')];

function enter(AInput: HTMLInputElement, AText: string) {
  act(() => {
    Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value')?.set?.call(AInput, AText);
    AInput.dispatchEvent(new Event('input', { bubbles: true }));
  });
}
const leave = (AInput: HTMLInputElement) => act(() => { AInput.dispatchEvent(new FocusEvent('focusout', { bubbles: true })); });

beforeEach(() => {
  host = document.body.appendChild(document.createElement('div'));
  root = createRoot(host);
});
afterEach(() => {
  act(() => root.unmount());
  host.remove();
});

describe('DateInput', () => {
  it('gün.ay.yıl gösterir, değeri yyyy-mm-dd verir', () => {
    show('2027-01-07');
    expect(inputs()[0].value).toBe('07.01.2027');
    enter(inputs()[0], '8.2.2027');
    expect(saved).toBe('2027-02-08');
    leave(inputs()[0]);
    expect(inputs()[0].value).toBe('08.02.2027');
  });

  it('yarım metin değeri değiştirmez, çıkınca eski tarih döner; boş metin boşaltır', () => {
    show('2027-01-07');
    enter(inputs()[0], '08.0');
    expect(saved).toBe('2027-01-07');
    leave(inputs()[0]);
    expect(inputs()[0].value).toBe('07.01.2027');
    enter(inputs()[0], '');
    expect(saved).toBe('');
  });

  it('takvimden seçilen gün yazılır', () => {
    show('');
    enter(inputs()[1], '2027-03-09');
    expect(saved).toBe('2027-03-09');
    expect(inputs()[0].value).toBe('09.03.2027');
  });

  it('tarih ve saat birlikte tek değerdir', () => {
    show('', true);
    enter(inputs()[0], '07.01.2027');
    expect(saved).toBe('2027-01-07T00:00');
    enter(inputs()[2], '14:30');
    expect(saved).toBe('2027-01-07T14:30');
  });
});
