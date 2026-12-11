# Ortak satırlar (bölge / güzergah ayar formları).
E, S, D, L, N = 'edt', 'spn', 'dtp', 'lkp', 'num'
B = {'max': 255}
TIME_ROW = [(E, 'Time', 'Time', 16047, {'maxlen': 5, 'text': '00:00'}),
            (S, 'Minutes', 'Minutes', 0, {'max': 1439}),
            (E, 'ReturnTime', 'Return time', 0, {'maxlen': 5, 'text': '00:00'}),
            (S, 'ReturnMinutes', 'Return minutes', 0, {'max': 1439})]
KM_ROW = [(S, 'Kilometer', 'Kilometer', 11926, {'max': 32767}),
          (S, 'ReturnKilometer', 'Return kilometer', 0, {'max': 32767}),
          (S, 'Order', 'Transfer Order', 15964, {'max': 32767}),
          (S, 'ReturnOrder', 'Return Transfer Order', 15969, {'max': 32767})]
AMOUNT_ROW = [(N, 'Multiply', 'Multiply', 16413, {}),
              (N, 'Amount', 'Amount', 16317, {}),
              (S, 'Category', 'Category', 10910, dict(B, value=1)),
              (S, 'Level', 'Level', 10782, dict(B, value=1))]
NOTES_ROW = [('txt', 'Notes', 'Notes', 11035, {'span': 4, 'rows': 2, 'maxlen': 180})]
CHECKS = [[('Status', 'Status', 10306, True)]]


def rules(cls, method, doc, lines):
    """LoadData'dan sonra çalışan kural yordamı: lines = [(kontrol, 'LIsNew' | 'False')]."""
    w = max(len(c) for c, _ in lines) + len('.Enabled')
    body = '\n'.join('  %s := %s;' % ((c + '.Enabled').ljust(w), v) for c, v in lines)
    uses_new = any(v == 'LIsNew' for _, v in lines)
    var = 'var\n  LIsNew: Boolean;\n' if uses_new else ''
    first = '  LIsNew := RecordID = 0;\n' if uses_new else ''
    return {
        'private': '  strict private\n    procedure %s;\n' % method,
        'extra_decl': '    procedure LoadData; override;\n',
        'extra_impl': '''
%s
procedure %s.%s;
%sbegin
%s%s
end;

procedure %s.LoadData;
begin
  inherited;
  %s;
end;
''' % (doc, cls, method, var, first, body, cls, method),
    }
