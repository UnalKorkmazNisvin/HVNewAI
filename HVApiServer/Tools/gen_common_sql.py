# -*- coding: utf-8 -*-
"""HVApiServer - [common] şemasındaki ÇOK DİLLİ ADLI kart tabloları için yordam üreteci.

Kullanım (Python 3):  python gen_common_sql.py specs/operators.py
Üretilen dosya: ..\\Sql\\<spec['file']>  (UTF-8 BOM + CRLF). Yordamlar: Get<Ad>List, Get<Ad>Item, Crud<Ad>.

Kalıp (bkz. HV-Gelistirme-Kurallari): yetki [system].[EntityFormID]('<Entity>', 0); liste ve tek kayıt Read ister;
adlar ve ipuçları çok dilli JSON'dur ([system].[SetCaptionText] / [MergeCaptionTexts]); kod, İngilizce ad ve
(boş değilse) Türkçe ad aktif kayıtlar arasında tekildir ('scope' verilirse o alanın değeri içinde);
iletişim detayları ([Commons] JSON'ı) esastır: 'mirror' kolonları kaydederken JSON'dan yazılır; silme Active = 9.

Spec sözlüğü: table, entity, key, seq, name, hint, code, title (Türkçe açıklama), file,
  cols   : [(kolon, tip, NULL gelirse varsayılan ifade | None)]   -- anahtar, ad ve ipucu kolonları hariç
  list   : liste yordamının kolonları;  filters: [(parametre = kolon adı)]  (int; <= 0 ise tümü)
  mirror : [(kolon, commonaddress altındaki yol, uzunluk)];  scope: tekillik kapsamı kolonu ya da None
  type_col: (isteğe bağlı) kaydın türünü taşıyan kolon; verilirse yetki türün formundan istenir
            ([system].[EntityFormID]('<Entity>', tür)) ve tür sonradan değiştirilemez. 'filters' içinde de olmalıdır.
  contacts: (isteğe bağlı) kartın iletişim rehberindeki OwnerType değeri (2 Hotels, 3 Operators); verilirse
            yazmadan sonra [workspace].[SyncContacts] çağrılır (017_workspace_contacts.sql).
"""
import importlib.util
import os
import sys


MIRROR_HEAD = (
    "\n            -- İletişim detayları (Commons JSON'ı) esastır: aynı bilgiyi taşıyan kolonlar JSON'dan yazılır.\n"
    "            -- E-fatura adresi eski kayıtlarda küçük harfli anahtarda (einvoice) durur: yenisi boşsa o yazılır,\n"
    "            -- ikisi de boşsa kolon boşalır.\n"
    "            IF ISJSON(@Commons) = 1\n                SELECT\n")


def wrap(items, indent, width=118):
    lines, cur = [], ''
    for it in items:
        piece = it + ', '
        if cur and len(indent + cur + piece.rstrip()) > width:
            lines.append(indent + cur.rstrip())
            cur = ''
        cur += piece
    lines.append(indent + cur.rstrip().rstrip(','))
    return '\n'.join(lines)


def build(sp):
    t, e, key, name, hint, code = sp['table'], sp['entity'], sp['key'], sp['name'], sp['hint'], sp['code']
    cols = sp['cols']
    names = [c[0] for c in cols]
    w = max(len(n) for n in names + ['UserTerminal', 'NamesJson']) + 1

    def sel(n):
        if n.startswith('Is'):
            return 'CAST(IIF(C.[%s] = 1, 1, 0) AS bit) AS [%s]' % (n, n)
        return 'C.[%s]' % n

    code_type = [c[1] for c in cols if c[0] == code][0]
    quote = "N''" if code_type.startswith('n') else "''"
    scope = sp.get('scope')
    scope_sql = '\n                       AND    C.[%s] = @%s' % (scope, scope) if scope else ''
    scope_txt = ' for this type' if scope else ''
    ty = sp.get('type_col')
    if ty:
        tp = {
            'list_type': 'ISNULL(@%s, 0)' % ty,
            'item_form': ("    -- Yetki kaydın türünün ([%s]) formuna göre denetlenir.\n"
                          "    DECLARE @RowType int = ISNULL((SELECT C.[%s]\n"
                          "                                   FROM   [common].[%s] AS C\n"
                          "                                   WHERE  C.[%s] = @%s\n"
                          "                                   AND    C.[Active] = 1), 0);\n"
                          "    DECLARE @FormID  int = [system].[EntityFormID]('%s', @RowType);\n"
                          % (ty, ty, t, key, key, e)),
            'crud_form': ("    DECLARE @FormID     int;\n    DECLARE @RowType    int;\n"
                          "    -- Gönderilen tür: aşağıda varsayılanla doldurulmadan önceki değer (NULL = gönderilmedi).\n"
                          "    DECLARE @TypeIn     int = @%s;\n" % ty),
            'grant_early': '',
            'rowtype_select': '\n                   @RowType  = C.[%s],' % ty,
            'type_check': ("\n            IF @Request = 'UPDATE' AND ISNULL(@TypeIn, @RowType) <> @RowType\n"
                           "                EXECUTE [system].[RaiseError] 422, 0, "
                           "N'The type of a record cannot be changed.';\n\n"
                           "            SET @%s = @RowType;\n" % ty),
            'grant_late': ("\n        -- Yetki, kaydın türünün formuna göre denetlenir (tür güncelleme ve silmede kayıttan gelir).\n"
                           "        SET @FormID = [system].[EntityFormID]('%s', ISNULL(@%s, 0));\n"
                           "        EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;\n" % (e, ty)),
            'grant_doc': 'kaydın türünün ([%s]) formu' % ty,
            'type_doc': 'tür',
        }
    else:
        tp = {
            'list_type': '0',
            'item_form': "    DECLARE @FormID int = [system].[EntityFormID]('%s', 0);\n" % e,
            'crud_form': "    DECLARE @FormID     int = [system].[EntityFormID]('%s', 0);\n" % e,
            'grant_early': '\n    EXECUTE [system].[RequireGrant] @UserId, @FormID, @GrantLevel;\n',
            'rowtype_select': '', 'type_check': '', 'grant_late': '',
            'grant_doc': '%s formu' % e, 'type_doc': '0',
        }
    p = {
        't': t, 'e': e, 'key': key, 'name': name, 'hint': hint, 'code': code, 'title': sp['title'],
        'file_no': sp['file'].split('_')[0], 'seq': sp['seq'], 'quote': quote, 'scope_sql': scope_sql,
        'scope_txt': scope_txt,
        'scope_doc': (" (aynı [%s] değeri içinde)" % scope) if scope else '',
        'contact_doc': (
            "   İletişim: [Commons] kolonundaki JSON (iletişim detayları) esastır; aynı bilgiyi taşıyan kolonlar\n"
            "             (%s) kaydederken JSON'dan yazılır.\n" % ', '.join(m[0] for m in sp['mirror'])
            if sp['mirror'] else ''),
        'contact_rule': (
            "   - İletişim detayları (@Commons JSON'ı) esastır: %s kolonları JSON'daki değerlerle yazılır;\n"
            "     JSON'da olmayan anahtarın kolonu gönderilen değerle kalır, metinler kolon uzunluğuna kesilir.\n"
            % ', '.join(m[0] for m in sp['mirror']) if sp['mirror'] else ''),
        'filter_params': ''.join('    @%s int      = 0,\n' % f.ljust(10) for f in sp['filters']),
        'filter_where': ''.join('    AND    (ISNULL(@%s, 0) <= 0 OR C.[%s] = @%s)\n' % (f, f, f) for f in sp['filters']),
        'list': wrap([sel(n) for n in sp['list']] + ['N.TextEN AS NameEN', 'N.TextUser AS NameUser'],
                     '           ').lstrip(),
        'item': wrap([sel(n) for n in [key] + names] +
                     ['N.TextEN AS NameEN', 'N.TextTR AS NameTR', 'N.TextUser AS NameUser', 'H.TextEN AS HintEN',
                      'H.TextTR AS HintTR', 'H.TextUser AS HintUser', 'C.[%s] AS NamesJson' % name,
                      'C.[%s] AS HintsJson' % hint, 'CONVERT(bigint, C.[Version]) AS [RowVersion]', 'C.[CreatedBy]', 'C.[CreatedTerminal]', 'C.[CreatedAt]',
                      'C.[UpdatedBy]', 'C.[UpdatedTerminal]', 'C.[UpdatedAt]'], '           ').lstrip(),
        'params': '\n'.join('    @%s %s,' % (n.ljust(w), ty) for n, ty, d in cols),
        'defaults': ',\n'.join('                   @%s = ISNULL(@%s, %s)' % (n.ljust(w), n, d)
                               for n, ty, d in cols if d is not None and n != code),
        'mirror_block': '' if not sp['mirror'] else MIRROR_HEAD + ',\n'.join("                       @%s =\n                           ISNULL(LEFT(%s, %d), @%s)" % (
            c, ("COALESCE(NULLIF(JSON_VALUE(@Commons, '$.commonaddress.email.eInvoice'), ''),\n"
                "                                                NULLIF(JSON_VALUE(@Commons, '$.commonaddress.email.einvoice'), ''),\n"
                "                                                JSON_VALUE(@Commons, '$.commonaddress.email.eInvoice'),\n"
                "                                                JSON_VALUE(@Commons, '$.commonaddress.email.einvoice'))"
                if k == 'email.eInvoice' else "JSON_VALUE(@Commons, '$.commonaddress.%s')" % k), ln, c)
            for c, k, ln in sp['mirror']) + ';\n',
        'ins_cols': '                (' + wrap(['[%s]' % key, '[%s]' % name, '[%s]' % hint] + ['[%s]' % n for n in names] +
                                               ['[Active]', '[CreatedBy]', '[CreatedTerminal]'],
                                               '                 ').lstrip() + ')',
        'ins_vals': '                (' + wrap(['@' + key, '@NameJson', '@HintJson'] + ['@' + n for n in names] +
                                               ['1', '@UserId', '@UserTerminal'], '                 ').lstrip() + ');',
        'upd': ',\n'.join('                   %s = @%s' % (('[%s]' % n).ljust(w + 2), n) for n in names),
        'w': w,
        'contacts_doc': (
            "   - Yazmadan sonra kartın iletişim detayları rehbere eşitlenir: [workspace].[SyncContacts]\n"
            "     (017_workspace_contacts.sql; bu dosyadan önce çalıştırılmış olmalı).\n"
            if sp.get('contacts') else ''),
        'contacts_hook': (
            "\n        -- İletişim detayları rehbere eşitlenir (silmede kartın rehber satırları da silinmiş "
            "işaretlenir).\n"
            "        EXECUTE [workspace].[SyncContacts] %d, @%s, @UserId, @UserTerminal;\n" % (sp['contacts'], key)
            if sp.get('contacts') else ''),
    }
    p.update(tp)
    for k in ('key', 'Language', 'NameEN', 'NameTR', 'NameUser', 'HintEN', 'HintTR', 'HintUser', 'NamesJson',
              'HintsJson', 'RowVersion', 'UserId', 'UserTerminal', 'Request'):
        p['p_' + k] = (key if k == 'key' else k).ljust(w)
    dates = ''
    if 'DateFrom' in names and 'DateTo' in names:
        dates = ("\n            IF @DateFrom IS NOT NULL AND @DateTo IS NOT NULL AND @DateTo < @DateFrom\n"
                 "                EXECUTE [system].[RaiseError] 400, 0, "
                 "N'The end date cannot be earlier than the start date.';\n")
    p['dates'] = dates
    tpl = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'common_ml_template.sql'),
               encoding='utf-8').read()
    return tpl % p


def main():
    path = sys.argv[1]
    mod = importlib.util.spec_from_file_location('spec', path)
    m = importlib.util.module_from_spec(mod)
    mod.loader.exec_module(m)
    sql = build(m.SPEC).replace('\r\n', '\n').replace('\n', '\r\n')
    out = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Sql', m.SPEC['file']))
    with open(out, 'wb') as f:
        f.write(b'\xef\xbb\xbf' + sql.encode('utf-8'))
    print('written', out)


if __name__ == '__main__':
    main()
