import { useEffect, useState, type ReactNode } from 'react';
import { NavLink } from 'react-router';
import { C_GLYPH_CHEVRON_DOWN, C_GLYPH_CHEVRON_UP } from '../lib/catalog';
import { iconSvg, type IconName } from '../lib/icons';

/**
 * Yan menü öğesi (masaüstü TNavPane.AddItem). `to` verilirse sayfa bağlantısı, `onSelect` verilirse eylem,
 * `children` verilirse açılıp kapanan gruptur. `enabled: false` öğe görünür ama tıklanamaz (yetki yok).
 */
export interface NavPaneItem {
  key: string;
  label: string;
  glyph: IconName;
  to?: string;
  /** Bağlantı yalnızca tam eşleşmede seçili görünsün (ör. Home, Dashboard). */
  end?: boolean;
  onSelect?: () => void;
  enabled?: boolean;
  children?: NavPaneItem[];
}

interface NavPaneProps {
  label: string;
  items: NavPaneItem[];
  /** Alta sabitlenen öğeler (Sign out). */
  footer?: NavPaneItem[];
  compact: boolean;
  /** Arama metni: yalnızca başlığı uyan sayfa öğeleri düz liste olarak kalır. */
  filter?: string;
  /** Açık olması gereken grup anahtarları (seçili sayfanın grubu). */
  activeGroups?: string[];
  /** Gruplar açık başlasın (modül menüsü). */
  expandAll?: boolean;
  header?: ReactNode;
  className?: string;
}

/** Gömülü SVG simge (src/lib/icons.ts); rengi yazı renginden alır. İçerik pakette sabittir, dışarıdan gelmez. */
export function Glyph({ glyph }: { glyph: IconName }) {
  return <span className="glyph" aria-hidden dangerouslySetInnerHTML={{ __html: iconSvg(glyph) }} />;
}

function containsText(AText: string, AFilter: string): boolean {
  return AText.toLocaleLowerCase('tr').includes(AFilter.toLocaleLowerCase('tr'));
}

function leaves(AItems: NavPaneItem[]): NavPaneItem[] {
  return AItems.flatMap((I) => (I.children ? leaves(I.children) : [I]));
}

export function NavPane({ label, items, footer = [], compact, filter = '', activeGroups = [], expandAll = false, header, className }: NavPaneProps) {
  const [expanded, setExpanded] = useState<Set<string>>(
    () => new Set(expandAll ? items.filter((I) => I.children).map((I) => I.key) : activeGroups),
  );
  const groupsKey = expandAll ? items.filter((I) => I.children).map((I) => I.key).join('|') : '';

  // Modül değişince (yeni gruplar) hepsi yeniden açılır.
  useEffect(() => {
    if (groupsKey) setExpanded(new Set(groupsKey.split('|')));
  }, [groupsKey]);
  const activeKey = activeGroups.join('|');

  // Seçili sayfanın grubu açılır (bağlantıyla doğrudan gelindiğinde).
  useEffect(() => {
    if (activeGroups.length === 0) return;
    setExpanded((E) => new Set([...E, ...activeGroups]));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [activeKey]);

  function toggle(AKey: string) {
    setExpanded((E) => {
      const LNext = new Set(E);
      if (LNext.has(AKey)) LNext.delete(AKey);
      else LNext.add(AKey);
      return LNext;
    });
  }

  function renderLeaf(AItem: NavPaneItem, ANested: boolean) {
    const LClass = `nav-item${ANested && !compact ? ' nav-item-nested' : ''}`;
    const LContent = (
      <>
        <Glyph glyph={AItem.glyph} />
        <span className="nav-label">{AItem.label}</span>
      </>
    );
    if (AItem.enabled === false) {
      return (
        <span className={`${LClass} nav-item-disabled`} title={compact ? AItem.label : 'You do not have permission to open this'} aria-disabled>
          {LContent}
        </span>
      );
    }
    if (AItem.to) {
      return (
        <NavLink to={AItem.to} end={AItem.end} className={LClass} title={compact ? AItem.label : undefined}>
          {LContent}
        </NavLink>
      );
    }
    return (
      <button type="button" className={LClass} onClick={AItem.onSelect} title={compact ? AItem.label : undefined}>
        {LContent}
      </button>
    );
  }

  function renderItem(AItem: NavPaneItem) {
    if (!AItem.children) return <li key={AItem.key}>{renderLeaf(AItem, false)}</li>;
    const LOpen = expanded.has(AItem.key);
    return (
      <li key={AItem.key}>
        <button
          type="button"
          className="nav-item nav-group"
          aria-expanded={LOpen}
          onClick={() => toggle(AItem.key)}
          title={compact ? AItem.label : undefined}
        >
          <Glyph glyph={AItem.glyph} />
          <span className="nav-label">{AItem.label}</span>
          {!compact && (
            <span className="nav-chevron">
              <Glyph glyph={LOpen ? C_GLYPH_CHEVRON_UP : C_GLYPH_CHEVRON_DOWN} />
            </span>
          )}
        </button>
        {LOpen && (
          <ul className="nav-list">
            {AItem.children.map((C) => (
              <li key={C.key}>{renderLeaf(C, true)}</li>
            ))}
          </ul>
        )}
      </li>
    );
  }

  const LFiltered = filter.trim() ? leaves(items).filter((I) => containsText(I.label, filter.trim())) : null;

  return (
    <nav className={`nav-pane${compact ? ' nav-pane-compact' : ''}${className ? ` ${className}` : ''}`} aria-label={label}>
      {header}
      <ul className="nav-list nav-main">
        {LFiltered
          ? LFiltered.map((I) => <li key={I.key}>{renderLeaf(I, false)}</li>)
          : items.map(renderItem)}
        {LFiltered && LFiltered.length === 0 && <li className="nav-empty muted small">No matching items</li>}
      </ul>
      {footer.length > 0 && <ul className="nav-list nav-footer">{footer.map((I) => <li key={I.key}>{renderLeaf(I, false)}</li>)}</ul>}
    </nav>
  );
}
