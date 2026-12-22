// Sayfadaki sabit arayüz metinlerini (buton, sekme, başlık, mesaj, placeholder / title) kullanıcının diline çevirir.
// Metinler bileşenlerde İngilizce yazılır; burada caption sözlüğüyle (uiTexts) eşlenir. Yalnızca metin düğümünün
// değeri ve öznitelik değiştirilir, düğüm eklenmez / çıkarılmaz; React'in DOM'u bozulmaz. React metni yeniden
// yazarsa gözlemci yeni İngilizce metni tekrar çevirir.
// Çevrilmeyenler: tablo gövdeleri (kayıt verisi; boş tablo mesajının hücresi hariç), translate="no" işaretli alanlar, script / style ve form değerleri.

import { uiText, type UiTexts } from './uiTexts';

const C_ATTRIBUTES = ['placeholder', 'title', 'aria-label'];
const C_EMPTY_CELL = 'td.empty, td.muted[colspan]';
const C_TABLE_BODY = 'tbody';
const C_SKIP_SELECTOR = '[translate="no"], script, style, textarea, [contenteditable="true"]';
// Sonundaki ':' ya da '…' sözlükte aranmaz, çeviriye geri eklenir ("Code:" -> "Kod:").
const C_SUFFIX = /^(.*?)(\s*(?::|…|\.\.\.))$/;

interface Original {
  english: string;
  translated: string;
}

function translateText(ATexts: UiTexts, AText: string): string {
  const LMatch = /^(\s*)(.*?)(\s*)$/s.exec(AText);
  if (!LMatch || LMatch[2] === '') return AText;
  const [, LLead, LCore, LTrail] = LMatch;
  let LResult = uiText(ATexts, LCore);
  if (LResult === LCore) {
    const LSuffix = C_SUFFIX.exec(LCore);
    if (LSuffix && LSuffix[1] !== '') {
      const LBase = uiText(ATexts, LSuffix[1]);
      if (LBase !== LSuffix[1]) LResult = LBase + LSuffix[2];
    }
  }
  return LResult === LCore ? AText : LLead + LResult + LTrail;
}

function skipped(ANode: Node): boolean {
  const LElement = ANode.nodeType === Node.ELEMENT_NODE ? (ANode as Element) : ANode.parentElement;
  if (!LElement || LElement.closest(C_SKIP_SELECTOR) !== null) return true;
  return LElement.closest(C_TABLE_BODY) !== null && LElement.closest(C_EMPTY_CELL) === null;
}

/**
 * ARoot altındaki metinleri ATexts ile çevirir ve değişiklikleri izler. Dönen fonksiyon izlemeyi durdurur ve
 * çevrilmiş metinleri (kullanıcı değiştirmediyse) İngilizcesine geri döndürür; dil değişince yeniden çağrılır.
 */
export function startUiTextTranslation(ARoot: HTMLElement, ATexts: UiTexts): () => void {
  if (ATexts.size === 0) return () => undefined;
  const LTextOriginals = new Map<Text, Original>();
  const LAttrOriginals = new Map<Element, Map<string, Original>>();

  const translateNode = (ANode: Text) => {
    const LValue = ANode.nodeValue ?? '';
    if (LTextOriginals.get(ANode)?.translated === LValue || skipped(ANode)) return;
    const LTranslated = translateText(ATexts, LValue);
    if (LTranslated === LValue) return;
    LTextOriginals.set(ANode, { english: LValue, translated: LTranslated });
    ANode.nodeValue = LTranslated;
  };

  const translateAttributes = (AElement: Element) => {
    if (skipped(AElement)) return;
    for (const LName of C_ATTRIBUTES) {
      const LValue = AElement.getAttribute(LName);
      if (LValue === null || LAttrOriginals.get(AElement)?.get(LName)?.translated === LValue) continue;
      const LTranslated = translateText(ATexts, LValue);
      if (LTranslated === LValue) continue;
      if (!LAttrOriginals.has(AElement)) LAttrOriginals.set(AElement, new Map());
      LAttrOriginals.get(AElement)!.set(LName, { english: LValue, translated: LTranslated });
      AElement.setAttribute(LName, LTranslated);
    }
  };

  const translateTree = (ANode: Node) => {
    if (ANode.nodeType === Node.TEXT_NODE) {
      translateNode(ANode as Text);
      return;
    }
    // Tabloya sonradan eklenen satırda boş tablo mesajı olabilir; veri hücreleri aşağıda tek tek elenir.
    if (ANode.nodeType !== Node.ELEMENT_NODE || (ANode as Element).closest(C_SKIP_SELECTOR)) return;
    translateAttributes(ANode as Element);
    const LWalker = document.createTreeWalker(ANode, NodeFilter.SHOW_TEXT | NodeFilter.SHOW_ELEMENT);
    for (let N = LWalker.nextNode(); N; N = LWalker.nextNode()) {
      if (N.nodeType === Node.TEXT_NODE) translateNode(N as Text);
      else translateAttributes(N as Element);
    }
  };

  translateTree(ARoot);
  const LObserver = new MutationObserver((AMutations) => {
    for (const M of AMutations) {
      if (M.type === 'characterData') translateNode(M.target as Text);
      else if (M.type === 'attributes') translateAttributes(M.target as Element);
      else M.addedNodes.forEach(translateTree);
    }
  });
  LObserver.observe(ARoot, { subtree: true, childList: true, characterData: true, attributes: true, attributeFilter: C_ATTRIBUTES });

  return () => {
    LObserver.disconnect();
    LTextOriginals.forEach((O, N) => {
      if (N.nodeValue === O.translated) N.nodeValue = O.english;
    });
    LAttrOriginals.forEach((AMap, E) =>
      AMap.forEach((O, LName) => {
        if (E.getAttribute(LName) === O.translated) E.setAttribute(LName, O.english);
      }),
    );
  };
}
