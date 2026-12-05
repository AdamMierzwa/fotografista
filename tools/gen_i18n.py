# gen_i18n.py - odpowiednik tools\gen_i18n.ps1 bez PowerShella (2026-12-05).
# Generuje blok TextTable w uI18n.pas z 9 plikow i18n/*.tsv. Operuje na
# bajtach z jawnym UTF-8: odczyt utf-8-sig (zdejmuje BOM), zapis BOM + CRLF,
# dokladnie jak WriteAllText z UTF8Encoding(true) w wersji .ps1.
# Uzycie (Git Bash):  python tools/gen_i18n.py
#   opcjonalnie:      python tools/gen_i18n.py <katalog_tsv> <uI18n.pas> <wynik.pas>
# Walidacja jak w .ps1: dokladnie jeden BOM, tylko CRLF, identyczne ID,
# brak duplikatow EN, brak pustych tlumaczen i TAB/nowych linii.
# Do tego typografia wszystkich jezykow (tools/typografia.py) - od 2026-12-05.
import os, re, sys

LANGS = ['EN', 'PL', 'CS', 'FR', 'DE', 'IT', 'ES', 'PT', 'AF']
FNAME = {'EN': 'english', 'PL': 'polish', 'CS': 'czech', 'FR': 'french',
         'DE': 'german', 'IT': 'italian', 'ES': 'spanish', 'PT': 'portuguese',
         'AF': 'afrikaans'}
BOM = b'\xef\xbb\xbf'

def fail(msg):
    sys.exit('BLAD: ' + msg)

def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    i18n = sys.argv[1] if len(sys.argv) > 1 else os.path.join(root, 'i18n')
    pas = sys.argv[2] if len(sys.argv) > 2 else os.path.join(root, 'uI18n.pas')
    out_path = sys.argv[3] if len(sys.argv) > 3 else pas
    strict = len(sys.argv) <= 1   # kontrola BOM/CRLF tylko na prawdziwych plikach

    by_lang = {}
    for L in LANGS:
        path = os.path.join(i18n, FNAME[L] + '.tsv')
        raw = open(path, 'rb').read()
        if strict:
            if raw.count(BOM) != 1 or not raw.startswith(BOM):
                fail(f'{FNAME[L]}.tsv: oczekiwano dokladnie jednego BOM na poczatku')
            if raw.replace(b'\r\n', b'').count(b'\n') or raw.replace(b'\r\n', b'').count(b'\r'):
                fail(f'{FNAME[L]}.tsv: koniec linii inny niz CRLF')
            if not raw.endswith(b'\r\n'):
                fail(f'{FNAME[L]}.tsv: brak koncowego CRLF')
        text = raw.decode('utf-8-sig')
        if '�' in text:
            fail(f'{FNAME[L]}.tsv: znak zastepczy U+FFFD (uszkodzone kodowanie)')
        lines = re.split(r'\r\n|\n|\r', text)
        if lines and lines[-1] == '':
            lines.pop()
        m = {}
        for line in lines:
            parts = line.split('\t', 1)
            if len(parts) != 2 or parts[0] == '':
                fail(f"zla linia w {FNAME[L]}.tsv: '{line}'")
            m[parts[0]] = parts[1]
        by_lang[L] = m

    base = set(by_lang['EN'])
    for L in LANGS:
        s = set(by_lang[L])
        if base - s: fail(f"ID z english.tsv bez odpowiednika w {FNAME[L]}.tsv: {','.join(sorted(base - s))}")
        if s - base: fail(f"nadmiarowe ID w {FNAME[L]}.tsv: {','.join(sorted(s - base))}")
    seen = {}
    for k, v in by_lang['EN'].items():
        if v in seen: fail(f"duplikat EN: '{v}' (ID {seen[v]} i {k})")
        seen[v] = k
    for L in LANGS:
        for k, v in by_lang[L].items():
            if v == '': fail(f'puste tlumaczenie {L} dla ID {k}')
            if re.search(r'[\t\r\n]', v): fail(f'TAB/nowa linia w {L} dla ID {k}')
    # Typografia wszystkich jezykow (reguly w tools/typografia.py, w tym
    # francuskie spacje z tools/fr_typo.py): kazde naruszenie blokuje generowanie.
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import typografia
    bad = typografia.check({FNAME[L]: by_lang[L] for L in LANGS})
    if bad:
        for c, items in bad.items():
            print(f'  {c}: {len(items)}')
            for s in items[:5]:
                print('    ' + s.encode('ascii', 'backslashreplace').decode())
        fail('naruszenia typografii (wyzej). Pelny raport: python tools/typografia.py')

    ids = sorted(by_lang['EN'], key=int)
    rows = []
    for n, i in enumerate(ids):
        e = {L: by_lang[L][i].replace("'", "''") for L in LANGS}
        sep = ',' if n < len(ids) - 1 else ''
        rows.append(f"    (EN: '{e['EN']}'; PL: '{e['PL']}'; CS: '{e['CS']}';")
        rows.append(f"     FR: '{e['FR']}'; DE: '{e['DE']}'; IT: '{e['IT']}';")
        rows.append(f"     ES: '{e['ES']}'; PT: '{e['PT']}'; AF: '{e['AF']}'){sep}")

    content = open(pas, 'rb').read().decode('utf-8-sig')
    plines = content.split('\r\n')
    bi = max((k for k, l in enumerate(plines) if '// BEGIN GENERATED TEXTABLE' in l), default=-1)
    ei = max((k for k, l in enumerate(plines) if '// END GENERATED TEXTABLE' in l), default=-1)
    if bi < 0 or ei < 0: fail('nie znaleziono znacznikow GENERATED w uI18n.pas')
    if ei <= bi: fail('bledna kolejnosc znacznikow')
    block = ['  // BEGIN GENERATED TEXTABLE - nie edytować ręcznie, generuje tools' + '\\' + 'gen_i18n.ps1',
             f'  TextTable: array[0..{len(ids) - 1}] of TTextRec = ('] + rows + ['  );', '  // END GENERATED TEXTABLE']
    out = plines[:bi] + block + plines[ei + 1:]
    open(out_path, 'wb').write(BOM + '\r\n'.join(out).encode('utf-8'))
    print(f'Zapisano {out_path}: {len(ids)} rekordow.')

main()
