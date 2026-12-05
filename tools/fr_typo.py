# fr_typo.py - francuskie spacje przed znakami interpunkcji w i18n/french.tsv.
#
# Reguly pliku (stan na 2026-12-05, 193 + 7 + 2 + 5 zgodnych wpisow):
#   spacja nierozdzielajaca U+00A0 przed ':' i '»' oraz po '«',
#   waska spacja nierozdzielajaca U+202F przed '!', '?' i ';'.
#
# Po co: agent nie potrafi wpisac U+00A0 ani U+202F narzedziem Edit - kazda
# taka spacja zamienia sie w zwykla (U+0020). Tak od 2026-09 trafilo do pliku
# 16 blednych spacji; w 9 dalszych tekstach spacji brakowalo calkiem. Ten skrypt je wykrywa i poprawia; gen_i18n.py wola
# check() i odmawia generowania, dopoki blad jest w pliku.
#
# Uzycie (Git Bash, w C:\Fotografista\Delphi):
#   python tools/fr_typo.py          - tylko lista bledow (nic nie zmienia)
#   python tools/fr_typo.py --fix    - poprawia french.tsv
# Zapis bajtowy: BOM i CRLF zostaja, zmieniaja sie tylko bledne spacje.
import os, re, sys

NBSP, NNBSP = '\u00a0', '\u202f'
# (wzorzec, poprawna spacja): wzorzec trafia w zwykla spacje (zamiana) albo
# w puste miejsce bez spacji (wstawienie). Wyjatek: proporcja typu 1:1.
SP = '   '
RULES = [
    (re.compile(r' (?=[:»])'), NBSP),
    (re.compile(r'(?<=«) '), NBSP),
    (re.compile(r' (?=[!?;])'), NNBSP),
    (re.compile(r'(?<=[^' + SP + r'\d])(?=:)|(?<=\d)(?=:(?!\d))'), NBSP),
    (re.compile(r'(?<=[^' + SP + r'])(?=»)'), NBSP),
    (re.compile(r'(?<=«)(?=[^' + SP + r'])'), NBSP),
    (re.compile(r'(?<=[^' + SP + r'])(?=[!?;])'), NNBSP),
]

def find(text):
    """Zwraca liste (id, tekst) linii z bledna spacja."""
    bad = []
    for line in text.split('\r\n'):
        if '\t' not in line:
            continue
        id_, t = line.split('\t', 1)
        if any(rx.search(t) for rx, _ in RULES):
            bad.append((id_, t))
    return bad

def fix_text(t):
    for rx, sp in RULES:
        t = rx.sub(sp, t)
    return t

def check(path):
    """Dla gen_i18n.py: lista bledow w pliku (pusta = zgodny)."""
    return find(open(path, 'rb').read().decode('utf-8-sig'))

def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    path = os.path.join(root, 'i18n', 'french.tsv')
    raw = open(path, 'rb').read()
    text = raw.decode('utf-8-sig')
    bad = find(text)
    for id_, t in bad:
        print(id_, t.replace(' ', '·'))   # · = zwykla spacja, widoczna
    print('Bledne linie:', len(bad))
    if '--fix' not in sys.argv or not bad:
        return
    out = []
    for line in text.split('\r\n'):
        if '\t' in line:
            id_, t = line.split('\t', 1)
            line = id_ + '\t' + fix_text(t)
        out.append(line)
    new_text = '\r\n'.join(out)
    plain = lambda s: re.sub('[' + SP + ']', '', s)
    if plain(new_text) != plain(text):
        sys.exit('BLAD: zmienilo sie cos poza spacjami - nic nie zapisano')
    open(path, 'wb').write(b'\xef\xbb\xbf' + new_text.encode('utf-8'))
    new = open(path, 'rb').read()
    print('Poprawiono', path, '- ponownie:', len(find(new.decode('utf-8-sig'))), 'blednych')

if __name__ == '__main__':
    main()
