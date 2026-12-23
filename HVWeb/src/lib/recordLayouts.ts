// Kaydı listenin yanında açılan ekranların düzeni: alanların bölümleri, kayıt açıkken kalan sütunlar ve
// listenin üstündeki süzgeçler. Düzeni olmayan ekranlar kaydı eskisi gibi sağdan açılan panelde gösterir.
import type { ScreenDef } from './catalog';
import type { FieldSpec } from './recordForm';

export interface LayoutSection {
  title: string;
  fields: string[];
}

export interface RecordLayout {
  sections: LayoutSection[];
  /** Alan başlıkları: masaüstü formundaki İngilizce metin; çevirisi aynı CaptionID'den gelir. */
  labels: Readonly<Record<string, string>>;
  /** İki sütun kaplayan alanlar. */
  wideFields: string[];
  /** Şimdilik kapalı alanlar: formda gösterilmez, kayıttaki değeri korunur. */
  hiddenFields: string[];
  /** Kayıt başlığında numaranın yanında görünen kod alanı. */
  codeField: string;
  /** Kayıt açıkken listede kalan sütunlar. */
  compactColumns: string[];
  /** Numarası listede gelen, adı seçim listesinden (ScreenLookups) bulunan sütunlar. */
  lookupColumns: Array<{ field: string; title: string; after: string }>;
  /** Araç çubuğundaki seçim kutuları (liste yordamının süzgeç parametreleri). */
  filterFields: Array<{ field: string; title: string }>;
}

/** Bölümlerde adı geçmeyen alanlar kaybolmasın diye bu bölümde toplanır. */
export const C_SECTION_OTHER = 'Other';

const C_LAYOUTS: Readonly<Record<string, RecordLayout>> = {
  operators: {
    sections: [
      {
        title: 'General',
        fields: ['NameEN', 'NameTR', 'NameUser', 'OperatorCode', 'CategoryID', 'CountryID', 'MarketID', 'MainOperatorID', 'Order', 'Status'],
      },
      { title: 'Other codes', fields: ['GiataCode', 'GroupCode', 'AlterCode', 'AcctCode'] },
      {
        title: 'Invoicing',
        fields: ['InvoicingID', 'PaymentID', 'DateFrom', 'DateTo', 'RateMin', 'RateMax', 'StayMin', 'StayMax'],
      },
      {
        title: 'Permissions',
        fields: [
          'IsContracting', 'IsIntegrated', 'IsCommon', 'IsVisibleToWeb', 'IsPermitable', 'IsOperational',
          'IsUnderMain', 'IsBuyingtoMain', 'IsSellingtoMain', 'IsSpecial', 'IsDefault',
        ],
      },
    ],
    labels: {
      NameEN: 'Name (English)', NameTR: 'Name (Turkish)', NameUser: 'Name (user language)',
      HintEN: 'Hint (English)', HintTR: 'Hint (Turkish)', HintUser: 'Hint (user language)',
      CategoryID: 'Operator type', CountryID: 'Country', MarketID: 'Market', MainOperatorID: 'Main operator',
      GiataCode: 'Giata code', AlterCode: 'Alter code', GroupCode: 'Group code', AcctCode: 'Account code',
      InvoicingID: 'Invoicing', PaymentID: 'Payment', RateMin: 'Min rate', RateMax: 'Max rate', StayMin: 'Min stay', StayMax: 'Max stay',
      IsContracting: 'Contracting', IsIntegrated: 'Integrated', IsCommon: 'Common', IsVisibleToWeb: 'Visible to web',
      IsPermitable: 'Permitable', IsOperational: 'Operational', IsUnderMain: 'Under main',
      IsBuyingtoMain: 'Buying to main', IsSellingtoMain: 'Selling to main',
      GroupID: 'Group', OperationID: 'Operation', AccountingID: 'Accounting', LocationID: 'Location', ReferenceID: 'Reference',
      TaxCode: 'Tax no', TaxName: 'Tax office', EInvoice: 'E-Invoice', EInvMail: 'E-invoice PK mail',
    },
    wideFields: ['NameEN', 'NameTR', 'NameUser', 'HintEN', 'HintTR', 'HintUser', 'MainOperatorID', 'InvoicingID', 'PaymentID', 'TaxName', 'EInvMail', 'IconID', 'AccountingID'],
    hiddenFields: ['LocationID'],
    codeField: 'OperatorCode',
    compactColumns: ['OperatorCode', 'Name', 'CountryID'],
    lookupColumns: [
      { field: 'CategoryID', title: 'Type', after: 'NameUser' },
      { field: 'CountryID', title: 'Country', after: 'CategoryID' },
    ],
    filterFields: [
      { field: 'CategoryID', title: 'Type' },
      { field: 'CountryID', title: 'Country' },
    ],
  },
};

/** Yan listesi olan ekranlarda (Side) kayıt için yer kalmaz; onlar panelle açılır. */
export function recordLayoutOf(ADef: ScreenDef): RecordLayout | undefined {
  return ADef.side ? undefined : C_LAYOUTS[ADef.entity.toLowerCase()];
}

/** Alanları bölümlere dağıtır; formda olmayan alanlar atlanır, boş bölüm döndürülmez. */
export function sectionFields(ALayout: RecordLayout, AFields: FieldSpec[]): Array<{ title: string; fields: FieldSpec[] }> {
  const LByName = new Map(AFields.map((F) => [F.name, F]));
  const LListed = new Set(ALayout.sections.flatMap((S) => S.fields));
  const LSections = ALayout.sections.map((S) => ({
    title: S.title,
    fields: S.fields.map((N) => LByName.get(N)).filter((F): F is FieldSpec => F !== undefined),
  }));
  LSections.push({ title: C_SECTION_OTHER, fields: AFields.filter((F) => !LListed.has(F.name)) });
  return LSections.filter((S) => S.fields.length > 0);
}

/** Listede AKey kaydının ADelta (-1 önceki, +1 sonraki) komşusu; yoksa 0. */
export function neighborId(AIds: number[], ACurrent: number, ADelta: -1 | 1): number {
  const LIndex = AIds.indexOf(ACurrent);
  return LIndex < 0 ? 0 : (AIds[LIndex + ADelta] ?? 0);
}
