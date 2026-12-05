# typografia.py - kontrola typografii w i18n/*.tsv (Python, bez PowerShella).
#
# Przeniesione 1:1 z tools/audyt_linguistic_qa.ps1 (2026-12-05) - te same
# reguly L1-L5 i ta sama tabela cudzyslowow zatwierdzona 2026-10-01 - plus
# L6: francuskie spacje nierozdzielajace (reguly w tools/fr_typo.py).
# Roznica wzgledem .ps1: gen_i18n.py wola check() przy kazdym generowaniu
# i ODMAWIA pracy przy naruszeniu. Skrypt .ps1 byl tylko raportem i nikt go
# nie uruchamial od 2026-10-03, wiec nie pilnowal nowych tekstow.
#
# Uzycie (Git Bash, w C:\Fotografista\Delphi):
#   python tools/typografia.py   - raport do tools/tmp/typografia.txt
#                                  i na ekran; kod wyjscia 1 przy naruszeniu
#
# Reguly:
#   L1a wielokropek: obie formy (... i …) w jednym tekscie
#   L1b wielokropek w srodku tekstu (FR: …, pozostale: ...)
#   L2  hiszpanski: odwrocone ¿ ¡ tylko na poczatku wyrazenia
#   L3a katalog z cudzyslowami typograficznymi i prostymi " naraz
#   L3b proste " w jezyku z ustalona para cudzyslowow
#   L3c zly znak zamkniecia cudzyslowu (tabela ponizej)
#   L5a kreska: jedna rola, rozne znaki w jednym katalogu
#   L5b polski: rola kreski niezgodna z PWN (ratyfikowane 2026-10-03;
#       myslnik = pauza U+2014, potwierdzone 2026-12-05)
#   L5c znak niewidoczny (U+200B, U+200C, U+00AD)
#   L5d przecinek bez spacji przed mala litera
#   L5e kreska spoza U+002D/U+2013/U+2014
#   L6  francuski: spacja nierozdzielajaca przed : ; ! ? » i po «
#   L4 (separatory liczb) celowo bez reguly - brak danych (pomiar 2026-09).
import os, re, sys

LANGS = ['english', 'polish', 'czech', 'french', 'german', 'italian',
         'spanish', 'portuguese', 'afrikaans']
TAGS = {'english': 'EN', 'polish': 'PL', 'czech': 'CS', 'french': 'FR',
        'german': 'DE', 'italian': 'IT', 'spanish': 'ES', 'portuguese': 'PT',
        'afrikaans': 'AF'}

ELL_UNI, ELL_DOTS = '\u2026', '...'
QUOTE_L, QUOTE_R_HI, QUOTE_R_LO = '\u201e', '\u201c', '\u201d'
GUILL_L, GUILL_R = '\u00ab', '\u00bb'
DASH_HY, DASH_EN, DASH_EM = '-', '\u2013', '\u2014'
DASH_ODD = ['\u2010', '\u2012', '\u2015']
INVISIBLE = {'\u200b': 'ZERO WIDTH SPACE', '\u200c': 'ZERO WIDTH NON-JOINER',
             '\u00ad': 'SOFT HYPHEN'}

# Tabela cudzyslowow, binarna: jedna poprawna para na jezyk.
# DE/CS: „…“ - zamkniecie U+201C (pulapka Unicode: U+201C jest zamknieciem
# w DE/CS, mimo nazwy LEFT DOUBLE QUOTATION MARK), U+201D to blad.
# PL: „…” - zamkniecie U+201D wg PWN. Poprawione 2026-12-05 (decyzja
# uzytkownika: obowiazuja normy PWN); tabela z 2026-10-01 wrzucala PL razem
# z DE/CS i przez to zglaszala poprawne polskie zamkniecie jako blad.
# IT/ES/PT: «…» (PT-PT). AF i EN pominiete: proste " dopuszczalne
# (decyzja uzytkownika 2026-10-01).
QUOTES = {
    'german':     (QUOTE_L, QUOTE_R_HI),
    'polish':     (QUOTE_L, QUOTE_R_LO),
    'czech':      (QUOTE_L, QUOTE_R_HI),
    'italian':    (GUILL_L, GUILL_R),
    'spanish':    (GUILL_L, GUILL_R),
    'portuguese': (GUILL_L, GUILL_R),
}
ALL_QUOTES = [QUOTE_L, QUOTE_R_HI, QUOTE_R_LO, GUILL_L, GUILL_R, '"']

def vis(v):
    """Tekst z widocznymi znakami specjalnymi (jak Vis w .ps1)."""
    for a, b in [(ELL_UNI, '[ELL]'), (ELL_DOTS, '[DOT3]'), ('\u202f', '[FN]'),
                 ('\u00a0', '[NB]'), ('\u00bf', '[INQ]'), ('\u00a1', '[EXC]'),
                 (QUOTE_L, '[,,]'), (QUOTE_R_HI, '[^^]'), (QUOTE_R_LO, '[^^]'),
                 (GUILL_L, '[<<]'), (GUILL_R, '[>>]'), (DASH_EM, '[MD]'),
                 (DASH_EN, '[ND]'), (DASH_HY, '[HY]')]:
        v = v.replace(a, b)
    for k, n in INVISIBLE.items():
        v = v.replace(k, '[' + n + ']')
    return v

def dash_roles(v):
    """(rola, znak) kazdej kreski; rola z sasiadow jak Get-DashRole w .ps1."""
    res = []
    for k, ch in enumerate(v):
        if ch not in (DASH_HY, DASH_EN, DASH_EM):
            continue
        prev = v[k - 1] if k > 0 else '\u00a0'
        nxt = v[k + 1] if k < len(v) - 1 else '\u00a0'
        wsP, wsN = prev.isspace(), nxt.isspace()
        if not wsP and not wsN and prev.isdecimal() and nxt.isdecimal():
            role = 'ZAKRES'
        elif wsP and wsN:
            role = 'SEPARATOR'
        elif not wsP and not wsN and prev.isalnum() and nxt.isalnum():
            role = 'ZLOZENIE'
        else:
            role = 'INNE'
        res.append((role, ch))
    return res

def quotation_use(v):
    """Proste " tworza pare cytatu (cale typu 5" x 3" nie sa cytatem)."""
    i = 0
    while True:
        i = v.find('"', i)
        if i < 0: return False
        j = v.find('"', i + 1)
        if j < 0: return False
        before = v[i - 1] if i > 0 else ''
        after = v[j + 1] if j + 1 < len(v) else ''
        if not (before.isdecimal() and after.isdecimal()):
            return True
        i = j + 1

def inverted_start(v, pos):
    """¿ ¡ na poczatku tekstu albo po znaku konczacym zdanie (i spacji)."""
    i = pos - 1
    while i >= 0 and v[i] in ' \u00a0\u202f':
        i -= 1
    return i < 0 or v[i] in '.!?:;\u00bf\u00a1'

CATS = [
    'L1a wielokropek: obie formy (...) i (…) w jednym tekscie',
    'L1b wielokropek w srodku tekstu (nie na koncu)',
    'L2 hiszpanski: odwrocony ? / ! poza poczatkiem wyrazenia',
    'L3a niespojnosc katalogu: cudzyslowy typograficzne i proste " naraz',
    'L3b proste " w jezyku z ustalona para cudzyslowow',
    'L3c zly znak zamkniecia cudzyslowu',
    'L5a kreska: jedna rola, rozne znaki w jednym katalogu',
    'L5b polski: rola kreski niezgodna z PWN',
    'L5c znak niewidoczny',
    'L5d przecinek bez spacji przed mala litera',
    'L5e kreska spoza U+002D/U+2013/U+2014',
    'L6 francuski: spacja nierozdzielajaca przed : ; ! ? » i po «',
]

def check(by_lang):
    """by_lang: {jezyk: {ID: tekst}} -> {kategoria: [opis]}; tylko naruszenia."""
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import fr_typo
    cat = {c: [] for c in CATS}
    L = lambda n: next(c for c in CATS if c.startswith(n + ' '))
    for lg in LANGS:
        t = by_lang[lg]
        ids = sorted(t, key=int)
        has_typo, straight = False, []
        dash_glyphs = {}
        tag = TAGS[lg]
        for i in ids:
            v = t[i]
            if ELL_UNI in v and ELL_DOTS in v:
                cat[L('L1a')].append(f'{i} {tag}={vis(v)}')
            want = ELL_UNI if lg == 'french' else ELL_DOTS
            mid = re.sub(r'\.\.\.\s*$' if want == ELL_DOTS else '\u2026\\s*$', '', v)
            if want in mid:
                cat[L('L1b')].append(f'{i} {tag}={vis(v)}   oczekiwano na koncu {want}')
            if lg == 'spanish' and v:
                if v[0] == '?':
                    cat[L('L2')].append(f'{i} ES={vis(v)}   na poczatku ? zamiast U+00BF')
                if v[0] == '!':
                    cat[L('L2')].append(f'{i} ES={vis(v)}   na poczatku ! zamiast U+00A1')
                for g in '\u00bf\u00a1':
                    p = v.find(g)
                    while p >= 0:
                        if not inverted_start(v, p):
                            cat[L('L2')].append(f'{i} ES={vis(v)}   U+{ord(g):04X} na pozycji {p}')
                        p = v.find(g, p + 1)
            if any(q in v for q in (QUOTE_L, QUOTE_R_HI, QUOTE_R_LO, GUILL_L, GUILL_R)):
                has_typo = True
            if quotation_use(v):
                straight.append(i)
            for role, g in dash_roles(v):
                dash_glyphs.setdefault(role, {}).setdefault(g, []).append(i)
                if lg == 'polish':
                    w = {'ZAKRES': DASH_EN, 'SEPARATOR': DASH_EM, 'ZLOZENIE': DASH_HY}.get(role)
                    if w and g != w:
                        cat[L('L5b')].append(f'{i} PL={vis(v)}   rola {role} ma byc U+{ord(w):04X}, jest U+{ord(g):04X}')
                if g in DASH_ODD:
                    cat[L('L5e')].append(f'{i} {tag}={vis(v)}   U+{ord(g):04X}')
            for g, n in INVISIBLE.items():
                p = v.find(g)
                while p >= 0:
                    cat[L('L5c')].append(f'{i} {tag}={vis(v)}   {n} na pozycji {p}')
                    p = v.find(g, p + 1)
            for k in range(len(v) - 1):
                if v[k] == ',' and v[k + 1].islower():
                    cat[L('L5d')].append(f'{i} {tag}={vis(v)}   przecinek na pozycji {k}')
            if lg == 'french' and any(rx.search(v) for rx, _ in fr_typo.RULES):
                cat[L('L6')].append(f'{i} FR={vis(v)}   poprawka: python tools/fr_typo.py --fix')
        # L5a: w .ps1 zbierane, ale nigdy nie raportowane - tak zostaje
        # (wlaczenie to nowa regula, do decyzji uzytkownika).
        if has_typo:
            for i in straight:
                cat[L('L3a')].append(f'{i} {tag}={vis(t[i])}')
        if lg in QUOTES:
            op, cl = QUOTES[lg]
            for i in straight:
                cat[L('L3b')].append(f'{i} {tag}={vis(t[i])}   para: {vis(op)}...{vis(cl)}')
            for i in ids:
                v = t[i]
                scan = 0
                while True:
                    o = v.find(op, scan)
                    if o < 0: break
                    close = next((ch for ch in v[o + 1:] if ch in ALL_QUOTES), None)
                    if close is not None and close != cl:
                        if close == QUOTE_R_LO and cl == QUOTE_R_HI:
                            why = 'U+201D zamiast U+201C (pulapka Unicode)'
                        elif close == QUOTE_R_HI and cl == QUOTE_R_LO:
                            why = 'U+201C (zamkniecie niemieckie) zamiast U+201D (PWN)'
                        elif close == '"':
                            why = 'proste " zamiast zamkniecia'
                        else:
                            why = f'U+{ord(close):04X} zamiast U+{ord(cl):04X}'
                        cat[L('L3c')].append(f'{i} {tag}={vis(v)}   {why}')
                    scan = o + 1
    return {c: x for c, x in cat.items() if x}

def load(i18n):
    out = {}
    for lg in LANGS:
        text = open(os.path.join(i18n, lg + '.tsv'), 'rb').read().decode('utf-8-sig')
        out[lg] = dict(l.split('\t', 1) for l in re.split(r'\r\n|\n', text) if '\t' in l)
    return out

def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    bad = check(load(os.path.join(root, 'i18n')))
    lines = ['TYPOGRAFIA i18n/*.tsv (tools/typografia.py)', '']
    for c in CATS:
        x = bad.get(c, [])
        lines += [f'=== {c} ===', f'  naruszen: {len(x)}'] + ['  ' + s for s in x] + ['']
    lines.append(f'Reguly z naruszeniami: {len(bad)}')
    rep = os.path.join(root, 'tools', 'tmp', 'typografia.txt')
    os.makedirs(os.path.dirname(rep), exist_ok=True)
    open(rep, 'wb').write(b'\xef\xbb\xbf' + '\r\n'.join(lines).encode('utf-8'))
    print(f'Raport: {rep}\nReguly z naruszeniami: {len(bad)}')
    for c, x in bad.items():
        print(f'  {c}: {len(x)}')
    sys.exit(1 if bad else 0)

if __name__ == '__main__':
    main()
