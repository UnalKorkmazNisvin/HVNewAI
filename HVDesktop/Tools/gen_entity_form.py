# -*- coding: utf-8 -*-
"""HVDesktop - tanım giriş formu üreteci (TfrmEntityEdit'ten türeyen .pas + .dfm).

Kullanım (Python 3):  python gen_entity_form.py <spec.py>
Spec dosyası bir sözlük tanımlar (örnek: Tools/specs/company.py):

  SPEC = {
    'unit': 'fCompanyEdit', 'form': 'frmCompanyEdit', 'cls': 'TfrmCompanyEdit',
    'entity': 'company', 'caption': 'Company', 'dir': 'Source/Forms/Common',
    'doc': '[common].[Company] giriş formu.',
    'rows': [ [alan, alan, ...], ... ],          # her satır en çok 4 sütun
    'checks': [ [kutu, kutu, ...], ... ],        # onay kutusu satırları
  }
  alan = (tür, Alan, Etiket, CaptionID, seçenekler)
    tür: 'edt' metin, 'spn' tam sayı, 'num' ondalık, 'dtp' tarih, 'lkp' arama alanı,
         'mem' çok satırlı metin (TMemo; kayda BAĞLANMAZ, forma özel kod okur/yazar; 'rows': kapladığı satır),
         'txt' kayda BAĞLI çok satırlı metin (TMemo, txt<Alan>; 'rows': kapladığı satır),
         'box' kayda bağlanmayan metin kutusu (TEdit, box<Alan>; ör. arama kutusu: forma özel kod okur),
         'cmb' kayda bağlanmayan seçim kutusu (TComboBox, cmb<Alan>, csDropDownList; öğeleri forma özel kod yazar),
         'grd' kayda bağlanmayan tablo (TDrawGrid, grd<Alan>; forma özel kod çizer; 'rows': kapladığı satır,
               'cols': sütun sayısı; 'iuses' içinde Vcl.Grids gerekir),
         'clb' işaretli liste (TCheckListBox; kayda bağlanmaz; 'iuses' içinde Vcl.CheckLst gerekir)
    seçenekler: {'span': 1|2|4, 'max': sayı sınırı, 'min': alt sınır (spn; verilmezse 0), 'maxlen': metin sınırı, 'tag': lkp varsayılanı,
                 'value': spn varsayılanı, 'text': edt varsayılanı (yeni kayıtta yazılı gelir)}
  kutu = (Alan, Etiket, CaptionID, işaretli mi)

Sekmeli form (isteğe bağlı): 'rows' / 'checks' yerine 'tabs' verilir; her sekme bir sayfadır:
    'tabs': [ {'name': 'General', 'caption': 'General', 'cap': CaptionID, 'rows': [...], 'checks': [...]},
              {'name': 'Contact', 'caption': 'Communication Details', 'cap': 18553, 'contact': True} ]
  'contact' sekmesi iletişim detaylarıdır (TfrmContactDetails sayfaya gömülür): JSON'ı taşıyan alan forma
  gizli kutu olarak konur -> ('hid', 'Commons', '', 0, {}); yükleme / denetim / kaydetme kodunu üreteç yazar.
  Bu formlarda implementation uses için 'uses': ['uLabelSets', ...] listesi, LoadData'ya eklenecek satırlar için
  'load_extra': '  satır;\n' kullanılır (LoadData'yı üreteç yazdığı için extra_impl içinde yeniden tanımlanmaz).
  'hid' türü: görünmeyen metin kutusu (etiketsiz, yer kaplamaz); kayıtla gidip gelen ama formda gösterilmeyen alan.

Yerleşim kuralları mevcut formlarla aynıdır (560 piksellik tasarım; TfrmBaseEdit açılışta genişletir):
sütunlar 24 / 155 / 286 / 417, genişlik 119 (iki sütun 250, dört sütun 512), satır aralığı 56.
Dosyalar: .pas UTF-8 BOM + CRLF, .dfm ASCII + CRLF.
"""
import importlib.util
import os
import sys

COLS = [24, 155, 286, 417]
WIDTH = {1: 119, 2: 250, 4: 512}
ROW = 56
LABEL_TOP = 12
EDIT_OFFSET = 20
HEADER = 116
FOOTER = 60
CHECK_ROW = 28
CLASS = {'edt': 'TEdit', 'num': 'TEdit', 'spn': 'TRzSpinEdit', 'dtp': 'TDateTimePicker', 'lkp': 'TButtonedEdit',
         'mem': 'TMemo', 'txt': 'TMemo', 'clb': 'TCheckListBox', 'box': 'TEdit',
         'cmb': 'TComboBox', 'grd': 'TDrawGrid'}
DATE = '46355.500000000000000000'


TAB_COLS = [8, 139, 270, 401]   # sekme sayfasının içindeki sütunlar
PGC_LEFT = 8
PGC_TOP = 8
PGC_WIDTH = 544
PGC_HEADER = 30                 # sekme başlıklarının yüksekliği
CONTACT_HEIGHT = 604            # iletişim detayları sayfasının en az yüksekliği (ünvan listesi görünsün)
MIN_PAGE_HEIGHT = 538           # sayfaların en az yüksekliği: TfrmBaseEdit'in eklediği dil detayları listesi
                                # kısa kalmasın (fBaseEdit.C_PAGES_MIN_CONTENT = 584 ile aynı sonuç)


def emit(rows, checks, cols, tab):
    """Alanların DFM metni (4 boşluk girintili), bildirimleri, kapladığı yükseklik ve sıradaki TabOrder."""
    body, decl_labels, decl_ctrls, decl_checks = [], [], [], []
    y = 0
    for row in rows:
        col = 0
        tall = 1
        labels, ctrls = [], []
        for kind, field, label, cap, opt in row:
            if kind == 'hid':
                ctrls.append('    object edt%s: TEdit\r\n      Left = %d\r\n      Top = 0\r\n      Width = 40\r\n'
                             '      Height = 25\r\n      TabStop = False\r\n      TabOrder = %d\r\n'
                             '      Visible = False\r\n    end\r\n' % (field, cols[0], tab))
                tab += 1
                decl_ctrls.append('    edt%s: TEdit;' % field)
                continue
            span = opt.get('span', 1)
            left = cols[col]
            width = WIDTH[span]
            lname = 'lblField' + field
            cname = kind + field
            labels.append('    object %s: TLabel\r\n' % lname + ('      Tag = %d\r\n' % cap if cap else '') +
                          '      Left = %d\r\n      Top = %d\r\n      Width = %d\r\n      Height = 17\r\n'
                          "      Caption = '%s'\r\n    end\r\n" % (left, y + LABEL_TOP, min(width, 8 * len(label)), label))
            c = '    object %s: %s\r\n' % (cname, CLASS[kind])
            if kind == 'lkp' and opt.get('tag'):
                c += '      Tag = %d\r\n' % opt['tag']
            high = opt.get('rows', 1) if kind in ('mem', 'txt', 'clb', 'grd') else 1
            tall = max(tall, high)
            c += '      Left = %d\r\n      Top = %d\r\n      Width = %d\r\n      Height = %d\r\n' % (
                left, y + LABEL_TOP + EDIT_OFFSET, width, 25 + (high - 1) * ROW)
            if kind in ('mem', 'txt'):
                if opt.get('maxlen'):
                    c += '      MaxLength = %d\r\n' % opt['maxlen']
                c += '      ScrollBars = ssVertical\r\n'
            if kind == 'cmb':
                c += '      Style = csDropDownList\r\n'
            if kind == 'grd':
                c += ('      ColCount = %d\r\n      DefaultRowHeight = 28\r\n      DefaultDrawing = False\r\n'
                      '      FixedCols = 0\r\n      Options = [goHorzLine, goRowSelect, goThumbTracking]\r\n'
                      '      RowCount = 2\r\n      ScrollBars = ssVertical\r\n' % opt.get('cols', 2))
            if kind == 'spn':
                c += '      Max = %d.000000000000000000\r\n' % opt.get('max', 2147483647)
                if opt.get('min'):
                    c += '      Min = %d.000000000000000000\r\n' % opt['min']
                if opt.get('value'):
                    c += '      Value = %d.000000000000000000\r\n' % opt['value']
            elif kind == 'dtp':
                c += '      Date = %s\r\n      Time = %s\r\n      ShowCheckbox = True\r\n      Checked = False\r\n' % (DATE, DATE)
            elif kind == 'num':
                c += "      MaxLength = 24\r\n      Text = '0'\r\n"
            elif kind == 'edt':
                if opt.get('maxlen'):
                    c += '      MaxLength = %d\r\n' % opt['maxlen']
                if opt.get('text'):
                    c += "      Text = '%s'\r\n" % opt['text']
            c += '      TabOrder = %d\r\n    end\r\n' % tab
            tab += 1
            ctrls.append(c)
            decl_labels.append('    %s: TLabel;' % lname)
            decl_ctrls.append('    %s: %s;' % (cname, CLASS[kind]))
            col += span
        assert col <= 4, 'satır 4 sütunu aşıyor: %r' % (row,)
        body += labels + ctrls
        if col > 0:
            y += ROW * tall
    y += LABEL_TOP
    for row in checks:
        for i, (field, label, cap, checked) in enumerate(row):
            # 'cbx' ile başlayan ad olduğu gibi kullanılır: kayda bağlanmayan onay kutusu (forma özel kod okur).
            cname = field if field.startswith('cbx') else 'chk' + field
            c = '    object %s: TCheckBox\r\n' % cname + ('      Tag = %d\r\n' % cap if cap else '')
            c += "      Left = %d\r\n      Top = %d\r\n      Width = 125\r\n      Height = 20\r\n      Caption = '%s'\r\n" % (
                cols[i], y, label)
            if checked:
                c += '      Checked = True\r\n      State = cbChecked\r\n'
            c += '      TabOrder = %d\r\n    end\r\n' % tab
            tab += 1
            body.append(c)
            decl_checks.append('    %s: TCheckBox;' % cname)
        y += CHECK_ROW
    return body, decl_labels, decl_ctrls, decl_checks, y + 16, tab


def indent(text, spaces):
    pad = ' ' * spaces
    return ''.join(pad + line + '\r\n' for line in text.split('\r\n') if line)


def build(spec):
    dfm = []
    contact_tab = None
    if spec.get('tabs'):
        decl_labels, decl_ctrls, decl_checks = [], [], []
        decl_pages = ['    pgcMain: TPageControl;']
        tab = 0
        inner = 0
        pages = []
        for t in spec['tabs']:
            pname = 'tab' + t['name']
            decl_pages.append('    %s: TTabSheet;' % pname)
            head = '      object %s: TTabSheet\r\n' % pname + ('        Tag = %d\r\n' % t['cap'] if t.get('cap') else '')
            head += "        Caption = '%s'\r\n" % t['caption']
            if t.get('contact'):
                contact_tab = pname
                pages.append(head + '      end\r\n')
                inner = max(inner, CONTACT_HEIGHT)
                continue
            b, dl, dc, dk, h, tab = emit(t['rows'], t.get('checks', []), TAB_COLS, tab)
            decl_labels += dl
            decl_ctrls += dc
            decl_checks += dk
            pages.append(head + indent(''.join(b), 4) + '      end\r\n')
            inner = max(inner, h)
        pgc_height = max(inner, MIN_PAGE_HEIGHT) + PGC_HEADER
        height = pgc_height + 2 * PGC_TOP
        body = ['    object pgcMain: TPageControl\r\n      Left = %d\r\n      Top = %d\r\n      Width = %d\r\n'
                '      Height = %d\r\n      ActivePage = tab%s\r\n      TabOrder = 0\r\n' % (
                    PGC_LEFT, PGC_TOP, PGC_WIDTH, pgc_height, spec['tabs'][0]['name'])] + pages + ['    end\r\n']
        decl_labels = decl_pages + decl_labels
    else:
        body, decl_labels, decl_ctrls, decl_checks, height, tab = emit(spec['rows'], spec['checks'], COLS, 0)
    client = HEADER + height + FOOTER
    dfm.append('inherited %s: %s\r\n' % (spec['form'], spec['cls']))
    dfm.append("  Caption = '%s'\r\n  ClientHeight = %d\r\n  ExplicitHeight = %d\r\n  TextHeight = 17\r\n" % (
        spec['caption'], client, client + 39))
    dfm.append('  inherited pnlFooter: TPanel\r\n    Top = %d\r\n    ExplicitTop = %d\r\n  end\r\n' % (
        HEADER + height, HEADER + height))
    dfm.append('  inherited pnlContent: TPanel\r\n    Height = %d\r\n    ExplicitHeight = %d\r\n' % (height, height))
    dfm += body
    dfm.append('  end\r\nend\r\n')
    extra = {k: spec.get(k, '') for k in ('extra_decl', 'extra_uses', 'extra_const', 'extra_impl')}
    # 'iuses': interface uses'a eklenecek unit'ler (sınıf bildiriminde kullanılan tipler için, ör. uEntityLookups).
    # 'private': sınıfa eklenecek "strict private" bölümü (alanlar ve yardımcı metotlar; başlığıyla birlikte).
    private = spec.get('private', '')
    iunits = list(spec.get('iuses', []))
    if contact_tab:
        # İletişim detayları sayfası: kodu üreteç yazar (bkz. uContactDetails.pas).
        assert not extra['extra_uses'], "'contact' sekmeli formda extra_uses yerine 'uses' listesi kullanılır"
        field = spec.get('contact_field', 'Commons')
        iunits.append('fContactDetails')
        assert not private, "'contact' sekmeli formda 'private' kullanılamaz"
        private = ('  strict private\n    /// İletişim detayları sayfasına gömülü form (ilk yüklemede oluşturulur; '
                   'sayfaya aittir).\n    FContact: TfrmContactDetails;\n')
        extra['extra_decl'] = ('    procedure FetchData; override;\n    procedure LoadData; override;\n'
                               '    function ValidateData(out AMessage: string): Boolean; override;\n'
                               '    procedure CollectData; override;\n') + extra['extra_decl']
        units = sorted(['uContactDetails'] + spec.get('uses', []), key=str.lower)
        extra['extra_uses'] = '\nuses\n' + ',\n'.join('  ' + u for u in units) + ';\n'
        extra['extra_impl'] = CONTACT_IMPL % {'cls': spec['cls'], 'tab': contact_tab, 'field': field,
                                              'load_extra': spec.get('load_extra', '')} + extra['extra_impl']
    pas = PAS % {
        'unit': spec['unit'], 'cls': spec['cls'], 'entity': spec['entity'], 'doc': spec['doc'],
        'decl': '\n'.join(decl_labels + decl_ctrls + decl_checks),
        # Forma özel kod (isteğe bağlı): protected bildirimleri, implementation uses, sabitler, gövdeler.
        'extra_decl': extra['extra_decl'], 'extra_uses': extra['extra_uses'],
        'extra_const': extra['extra_const'], 'extra_impl': extra['extra_impl'],
        'private': private, 'iuses': ''.join(',\n  ' + u for u in iunits),
    }
    return ''.join(dfm), pas.replace('\r\n', '\n').replace('\n', '\r\n')


PAS = """unit %(unit)s;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.WinXCtrls,
  Vcl.ComCtrls,
  Vcl.Mask,
  RzEdit,
  RzSpnEdt,
  fBaseEdit,
  fEntityEdit%(iuses)s;

type
  /// %(doc)s
  /// Kayıt okuma, kaydetme ve silme TfrmEntityEdit'tedir; alanlar denetimlerin adından bulunur
  /// (edtCode -> Code, spnGroup -> Group, lkpCountryID -> CountryID, chkStatus -> Status). Yeni bir alan
  /// eklemek için forma aynı kuralla adlandırılmış bir denetim koymak yeterlidir.
  /// Formun Tag değeri (FormID) açılırken [system].[EntityForms] satırından gelir: başlık ve yetki ondandır.
  %(cls)s = class(TfrmEntityEdit)
%(decl)s
%(private)s  protected
    function EntityName: string; override;
%(extra_decl)s  end;

implementation

{$R *.dfm}
%(extra_uses)s
const
  C_ENTITY_NAME = '%(entity)s';  // sunucudaki ad (entities uçları)
%(extra_const)s
function %(cls)s.EntityName: string;
begin
  Result := C_ENTITY_NAME;
end;
%(extra_impl)s
end.
"""


CONTACT_IMPL = """
// Kayıtla birlikte (arka planda) iletişim detaylarının ünvan listeleri de okunur.
procedure %(cls)s.FetchData;
begin
  inherited;
  TContactDetails.Preload;
end;

// İletişim detayları sayfası ilk yüklemede oluşturulur; her yüklemede kayıttaki JSON'la (gizli edt%(field)s
// kutusu) doldurulur. Sayfadaki değişiklikler ControlChanged ile forma bildirilir.
procedure %(cls)s.LoadData;
begin
  inherited;
%(load_extra)s  if FContact = nil then
    FContact := TContactDetails.CreateTab(%(tab)s, ControlChanged);
  TContactDetails.LoadTab(FContact, edt%(field)s.Text);
end;

// İletişim detayları kolona sığmıyorsa kayıt yapılmaz.
function %(cls)s.ValidateData(out AMessage: string): Boolean;
var
  LJson: string;
begin
  Result := inherited ValidateData(AMessage);
  if Result and (FContact <> nil) and not FContact.TryGetJson(LJson) then
  begin
    AMessage := TfrmContactDetails.TooLongMessage;
    Result   := False;
  end;
end;

// Kaydetmeden önce sayfadaki değerler JSON olarak gizli kutuya yazılır; kayıtla birlikte gider.
procedure %(cls)s.CollectData;
var
  LJson: string;
begin
  if (FContact <> nil) and FContact.TryGetJson(LJson) then
    edt%(field)s.Text := LJson;
  inherited;
end;
"""


def main():
    path = sys.argv[1]
    mod = importlib.util.spec_from_file_location('spec', path)
    m = importlib.util.module_from_spec(mod)
    mod.loader.exec_module(m)
    spec = m.SPEC
    dfm, pas = build(spec)
    root = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
    out = os.path.join(root, spec['dir'])
    os.makedirs(out, exist_ok=True)
    dfm.encode('ascii')
    with open(os.path.join(out, spec['unit'] + '.dfm'), 'wb') as f:
        f.write(dfm.encode('ascii'))
    with open(os.path.join(out, spec['unit'] + '.pas'), 'wb') as f:
        f.write(b'\xef\xbb\xbf' + pas.encode('utf-8'))
    print('written', spec['unit'], 'client height', dfm.split('ClientHeight = ')[1].split('\r\n')[0])


if __name__ == '__main__':
    main()
