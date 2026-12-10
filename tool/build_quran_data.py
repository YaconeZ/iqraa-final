#!/usr/bin/env python3
"""Genera assets/quran/mushaf_{hafs,warsh}.json a partir de los .docx oficiales del
Complejo del Rey Fahd (KFGQPC Hafs V30 / Warsh V30).

Cada .docx ES un Mushaf de 604 páginas: los saltos de página y de línea del documento son
los del Mushaf impreso (15 líneas por página; 8 en las páginas 1 y 2). Este script los
conserva tal cual. No corrige ni reconstruye ninguna aleya: solo reparte el texto en
páginas/líneas, marca a qué sura y aleya pertenece cada tramo (con el número que trae
el propio marcador ۝N) y comprueba la integridad.

Formato de cada línea:  [0, sura]               encabezado de sura
                        [1, texto]              basmala sin numerar
                        [2, sura, [[aleya, texto], ...]]   línea de texto

Uso: python3 tool/build_quran_data.py <carpeta con hafs-3.0/ y warsh-3.0/> [salida]"""
import json, pathlib, re, sys, unicodedata, zipfile
from xml.etree import ElementTree as ET

SRC = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path('.')
OUT = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else pathlib.Path(__file__).resolve().parent.parent / 'assets/quran'
W = '{http://schemas.openxmlformats.org/wordprocessingml/2006/main}'
FILES = {'hafs': 'hafs-3.0/KFGQPC Hafs V30.docx', 'warsh': 'warsh-3.0/KFGQPC Warsh V30.docx'}
TOTAL = {'hafs': 6236, 'warsh': 6214}
# Recuento canónico de aleyas por sura (Hafs): comprueba el texto de Hafs.
HAFS_COUNTS = [7,286,200,176,120,165,206,75,129,109,123,111,43,52,99,128,111,110,98,135,112,78,118,64,77,227,93,88,69,60,34,30,73,54,45,83,182,88,75,85,54,53,89,59,37,35,38,29,18,45,60,49,62,55,78,96,29,22,24,13,14,11,11,18,12,12,30,52,52,44,28,28,20,56,40,31,50,40,46,42,29,19,36,25,22,17,19,26,30,20,15,21,11,8,8,19,5,8,8,11,11,8,3,9,5,4,7,3,6,3,5,4,5,6]
TITLE = 'سُورَةُ '
MARK = re.compile(r'۝([٠-٩]+)')
AR = str.maketrans('٠١٢٣٤٥٦٧٨٩', '0123456789')


def base_letters(s):
    return ''.join(c for c in s if not c.isspace() and unicodedata.category(c) != 'Mn')


def nospace(s):
    return ''.join(c for c in s if not c.isspace())


def read_pages(docx):
    """Páginas -> líneas, en el orden del documento."""
    with zipfile.ZipFile(docx) as z:
        body = ET.fromstring(z.read('word/document.xml')).find(W + 'body')
        foot = ''
        for part in ('word/footer2.xml',):  # créditos del Complejo: van en el pie de página
            if part in z.namelist():
                foot += ' '.join(t.text or '' for t in ET.fromstring(z.read(part)).iter(W + 't'))
    pages, cur, line, raw = [], [], '', []

    def flush():
        nonlocal line
        s = line.strip(' \t\r\n')
        if s:
            cur.append(s)
        line = ''

    for p in body.iter(W + 'p'):
        for el in p.iter():
            if el.tag == W + 't':
                line += el.text or ''
                raw.append(el.text or '')
            elif el.tag == W + 'br':
                flush()
                if el.get(W + 'type') == 'page':
                    pages.append(cur[:])
                    cur.clear()
        flush()  # fin de párrafo
    pages.append(cur[:])
    return pages, re.sub(r'^\d+\s*', '', re.sub(r'\s+', ' ', foot).strip()), ''.join(raw)


def build(key):
    pages, credits, raw = read_pages(SRC / FILES[key])
    out_pages, surahs = [], []
    sura, ayah, expect_basmala = 0, 0, False
    for pno, lines in enumerate(pages, 1):
        ol = []
        for ln in lines:
            if ln.startswith(TITLE) and not MARK.search(ln):
                sura += 1
                ayah, expect_basmala = 0, sura != 9
                surahs.append({'id': sura, 'title': ln, 'ayahs': 0, 'page': pno})
                ol.append([0, sura])
                continue
            if (expect_basmala and not MARK.search(ln) and len(nospace(ln)) < 80
                    and base_letters(ln).startswith('بسم')):
                expect_basmala = False
                ol.append([1, ln])
                continue
            expect_basmala = False
            segs, pos = [], 0
            for m in MARK.finditer(ln):
                ayah += 1
                n = int(m.group(1).translate(AR))
                assert n == ayah, f'{key} p{pno}: sura {sura}, marcador {n} y se esperaba {ayah}'
                segs.append([ayah, ln[pos:m.end()].strip(' ')])
                pos = m.end()
            rest = ln[pos:].strip(' ')
            if rest:
                segs.append([ayah + 1, rest])  # sigue la aleya en curso (termina en otra línea/página)
            assert sura > 0 and segs, f'{key} p{pno}: línea sin sura o vacía'
            ol.append([2, sura, segs])
            surahs[-1]['ayahs'] = ayah
        out_pages.append(ol)
    return {'riwaya': key, 'source': pathlib.Path(FILES[key]).name, 'credits': credits,
            'surahs': surahs, 'pages': out_pages}, raw


def verify(key, doc, raw):
    pages, surahs = doc['pages'], doc['surahs']
    assert len(pages) == 604, f'{key}: {len(pages)} páginas'
    counts = [len(p) for p in pages]
    assert counts[:2] == [8, 8] and set(counts[2:]) == {15}, f'{key}: líneas por página {sorted(set(counts))}'
    assert len(surahs) == 114
    assert 'مجمع الملك فهد' in doc['credits'], f'{key}: faltan los créditos'
    assert sum(s['ayahs'] for s in surahs) == TOTAL[key], f"{key}: {sum(s['ayahs'] for s in surahs)} aleyas"
    if key == 'hafs':
        assert [s['ayahs'] for s in surahs] == HAFS_COUNTS, 'Hafs no coincide con el recuento canónico'
    # Integridad: todo carácter del documento (menos espacios) está en el JSON, en el mismo orden.
    rebuilt = ''
    for pg in pages:
        for ln in pg:
            if ln[0] == 0:
                rebuilt += surahs[ln[1] - 1]['title']
            elif ln[0] == 1:
                rebuilt += ln[1]
            else:
                rebuilt += ''.join(t for _, t in ln[2])
    assert nospace(rebuilt) == nospace(raw), f'{key}: el JSON no reproduce el documento'
    print(f"{key}: OK  604 páginas, {sum(counts)} líneas, 114 suras, {TOTAL[key]} aleyas, integridad verificada")


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    for key in FILES:
        doc, raw = build(key)
        verify(key, doc, raw)
        (OUT / f'mushaf_{key}.json').write_text(
            json.dumps(doc, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
        if key == 'hafs':
            # Nombres de sura en Unicode estándar (sin glifos especiales de Warsh): para listas,
            # notificaciones y pantalla de bloqueo, donde no se carga la fuente KFGQPC.
            names = [x['title'][len(TITLE):] for x in doc['surahs']]
            assert len(names) == 114 and all(names)
            (OUT / 'surah_names.json').write_text(json.dumps(names, ensure_ascii=False), encoding='utf-8')
