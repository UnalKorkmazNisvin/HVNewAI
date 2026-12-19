"""HappyVerse tasarım belirteçleri üreticisi (İ6).

Kaynak: Design/tokens.json (tek kaynak). Üretilenler (elle düzenlenmez):
  - HVDesktop/Source/Core/uDesignTokens.pas : Delphi sabitleri + C_TOKEN_TABLE (HVTests karşılaştırır)
  - Design/build/tokens.css                 : web için CSS değişkenleri (açık / koyu tema)
  - Design/build/tokens.flat.json           : mobil ve diğer istemciler için düz ad -> değer listesi

Kullanım (Python 3, depo kökünden ya da herhangi bir yerden):
  python Design/gen_design_tokens.py

Ad kuralı: "$" ile başlayan anahtarlar açıklamadır, atlanır. Yaprak (metin, sayı, liste) adı yolun noktalı
birleşimidir; "value" anahtarı ada eklenmez. Renklerde son parça light / dark'tır.
  color.surface.pane.light -> C_TOKEN_COLOR_SURFACE_PANE        (TColor)
  color.surface.pane.dark  -> C_TOKEN_COLOR_SURFACE_PANE_DARK   (TColor)
  space.s                  -> C_TOKEN_SPACE_S = 8               (96 dpi piksel)
  density.compact.rowHeight-> C_TOKEN_DENSITY_COMPACT_ROW_HEIGHT
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = os.path.join(ROOT, 'Design', 'tokens.json')
PAS = os.path.join(ROOT, 'HVDesktop', 'Source', 'Core', 'uDesignTokens.pas')
CSS = os.path.join(ROOT, 'Design', 'build', 'tokens.css')
FLAT = os.path.join(ROOT, 'Design', 'build', 'tokens.flat.json')
COLOR_RE = re.compile(r'^#[0-9A-Fa-f]{6}$')
PX_GROUPS = ('space', 'radius', 'font.size', 'density')


def flatten(node, path, out):
    for key, value in node.items():
        if key.startswith('$'):
            continue
        name = path if key == 'value' else (f'{path}.{key}' if path else key)
        if isinstance(value, dict):
            flatten(value, name, out)
        else:
            out.append((name, value))


def text_value(value):
    if isinstance(value, list):
        return ','.join(value)
    if isinstance(value, str) and COLOR_RE.match(value):
        return value.upper()
    return str(value)


def snake(name):
    parts = []
    for part in name.split('.'):
        parts.append(re.sub(r'(?<!^)(?=[A-Z])', '_', part).upper())
    return '_'.join(parts)


def pascal_name(name):
    if name.startswith('color.') and name.endswith('.light'):
        return 'C_TOKEN_' + snake(name[:-len('.light')])
    return 'C_TOKEN_' + snake(name)


def pascal_value(value):
    if isinstance(value, str) and COLOR_RE.match(value):
        rgb = value[1:].upper()
        return f'TColor($00{rgb[4:6]}{rgb[2:4]}{rgb[0:2]})', value.upper()
    if isinstance(value, list):
        return "'" + ','.join(value).replace("'", "''") + "'", None
    if isinstance(value, bool):
        raise ValueError('boolean token is not supported')
    if isinstance(value, int):
        return str(value), None
    if isinstance(value, str):
        return "'" + value.replace("'", "''") + "'", None
    raise ValueError(f'unsupported token value: {value!r}')


def write(path, text, bom):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = text.replace('\r\n', '\n').replace('\n', '\r\n').encode('utf-8')
    with open(path, 'wb') as handle:
        handle.write((b'\xef\xbb\xbf' if bom else b'') + data)


def build_pas(tokens):
    width = max(len(pascal_name(name)) for name, _ in tokens)
    lines = [
        'unit uDesignTokens;',
        '',
        '// ÜRETİLEN DOSYA: elle düzenlemeyin. Kaynak Design\\tokens.json; yeniden üretmek için',
        '// python Design\\gen_design_tokens.py. HVTests (TestDesignTokens) JSON ile bu birimin aynı olduğunu denetler.',
        '// Ölçüler 96 dpi pikseldir; formlar ScalePx / MulDiv(..., CurrentPPI, 96) ile ölçekler.',
        '',
        'interface',
        '',
        'uses',
        '  System.UITypes;',
        '',
        'const',
    ]
    for name, value in tokens:
        literal, comment = pascal_value(value)
        line = f'  {pascal_name(name).ljust(width)} = {literal};'
        if comment:
            line += f'  // {comment}'
        lines.append(line)
    lines += [
        '',
        'type',
        '  TDesignToken = record',
        '    Name: string;',
        '    Value: string;',
        '  end;',
        '',
        'const',
        f'  C_TOKEN_TABLE: array[0..{len(tokens) - 1}] of TDesignToken = (',
    ]
    for index, (name, value) in enumerate(tokens):
        sep = ',' if index < len(tokens) - 1 else ');'
        quoted = text_value(value).replace("'", "''")
        lines.append(f"    (Name: '{name}'; Value: '{quoted}'){sep}")
    lines += ['', 'implementation', '', 'end.', '']
    return '\n'.join(lines)


def css_value(name, value):
    if isinstance(value, list):
        return ', '.join(f'"{item}"' if ' ' in item else item for item in value)
    if isinstance(value, int) and name.startswith(PX_GROUPS):
        return f'{value}px'
    return text_value(value)


def build_css(tokens):
    light, dark, other = [], [], []
    for name, value in tokens:
        if name.startswith('color.'):
            base = '--hv-' + name[:name.rindex('.')].replace('.', '-')
            target = dark if name.endswith('.dark') else light
            target.append(f'  {kebab(base)}: {css_value(name, value)};')
        else:
            other.append(f'  {kebab("--hv-" + name.replace(".", "-"))}: {css_value(name, value)};')
    return '\n'.join([
        '/* ÜRETİLEN DOSYA: elle düzenlemeyin. Kaynak Design/tokens.json (python Design/gen_design_tokens.py). */',
        ':root {',
        *light,
        *other,
        '}',
        '',
        '[data-theme="dark"] {',
        *dark,
        '}',
        '',
        '@media (prefers-color-scheme: dark) {',
        '  :root:not([data-theme="light"]) {',
        *['  ' + line for line in dark],
        '  }',
        '}',
        '',
    ])


def kebab(name):
    return re.sub(r'(?<=[a-z0-9])(?=[A-Z])', '-', name).lower()


def main():
    with open(SOURCE, encoding='utf-8-sig') as handle:
        root = json.load(handle)
    tokens = []
    flatten(root, '', tokens)
    names = [name for name, _ in tokens]
    duplicates = {name for name in names if names.count(name) > 1}
    if duplicates:
        sys.exit(f'duplicate token names: {sorted(duplicates)}')
    for name, value in tokens:
        if name.startswith('color.') and not (isinstance(value, str) and COLOR_RE.match(value)):
            sys.exit(f'{name}: color must be #RRGGBB, got {value!r}')
    write(PAS, build_pas(tokens), bom=True)
    write(CSS, build_css(tokens), bom=False)
    flat = {name: text_value(value) for name, value in tokens}
    write(FLAT, json.dumps(flat, ensure_ascii=False, indent=2) + '\n', bom=False)
    print(f'{len(tokens)} tokens -> {os.path.relpath(PAS, ROOT)}, {os.path.relpath(CSS, ROOT)}, '
          f'{os.path.relpath(FLAT, ROOT)}')


if __name__ == '__main__':
    main()
