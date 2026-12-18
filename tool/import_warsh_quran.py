#!/usr/bin/env python3
"""Importa el texto Warsh proporcionado por el usuario sin perder la paginación de la app.

El archivo recibido contiene 114 suras y sus aleyas, pero no la distribución en
604 páginas. La app conserva la paginación y los cortes de línea del Mushaf
Warsh anterior, y sustituye el texto de cada segmento por el de la misma aleya
del nuevo archivo. Esto mantiene el pliegue, los toques y el resaltado de audio.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

MARK_RE = re.compile(r"\s*۝[٠-٩0-9]+.*$")


def tokens(text: str) -> list[str]:
    """Words used for distributing text across the old line segments."""
    return [word for word in re.split(r"\s+", MARK_RE.sub("", text).strip()) if word]


def marker_suffix(text: str) -> str:
    match = re.search(r"\s*۝[٠-٩0-9]+.*$", text)
    return match.group(0) if match else ""


def load_source(path: Path) -> dict[tuple[int, int], str]:
    raw = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(raw, list) or len(raw) != 114:
        raise ValueError("El quran.json debe contener una lista de 114 suras")
    verses: dict[tuple[int, int], str] = {}
    for surah in raw:
        sid = surah.get("id")
        items = surah.get("verses")
        if not isinstance(sid, int) or not isinstance(items, list):
            raise ValueError("Formato de sura no válido")
        for verse in items:
            aid, text = verse.get("id"), verse.get("text")
            if not isinstance(aid, int) or not isinstance(text, str):
                raise ValueError(f"Formato de aleya no válido en {sid}")
            verses[(sid, aid)] = text
    if len(verses) != 6214:
        raise ValueError(f"Se esperaban 6214 aleyas y se encontraron {len(verses)}")
    return verses


def main(source_path: Path, current_path: Path, output_path: Path) -> None:
    source = load_source(source_path)
    current = json.loads(current_path.read_text(encoding="utf-8"))
    if current.get("riwaya") != "warsh" or len(current.get("pages", [])) != 604:
        raise ValueError("El archivo base no es el Mushaf Warsh paginado esperado")

    # Precalcular las cantidades de palabras de cada segmento por aleya.
    segment_counts: dict[tuple[int, int], list[int]] = {}
    for page in current["pages"]:
        for line in page:
            if line[0] != 2:
                continue
            surah = line[1]
            for segment in line[2]:
                ref = (surah, segment[0])
                segment_counts.setdefault(ref, []).append(len(tokens(segment[1])))

    missing = set(segment_counts) - set(source)
    if missing:
        raise ValueError(f"Aleyas de la paginación ausentes en el nuevo archivo: {sorted(missing)[:5]}")

    # Ajustar solo los dos casos donde el nuevo texto fusiona/separa una palabra.
    # El sobrante se coloca en el último segmento para no mover páginas ni referencias.
    distributions: dict[tuple[int, int], list[int]] = {}
    for ref, counts in segment_counts.items():
        new_count = len(tokens(source[ref]))
        adjusted = list(counts)
        adjusted[-1] += new_count - sum(adjusted)
        if adjusted[-1] < 0:
            raise ValueError(f"No se puede distribuir la aleya {ref}: {counts} -> {new_count}")
        distributions[ref] = adjusted

    seen: dict[tuple[int, int], int] = {}
    pages = []
    for page in current["pages"]:
        new_page = []
        for line in page:
            kind = line[0]
            if kind == 0:
                new_page.append(line)
            elif kind == 1:
                # La basmala no forma parte de la lista de aleyas.
                new_page.append(line)
            elif kind == 2:
                surah = line[1]
                new_segments = []
                for segment in line[2]:
                    aid, old_text = segment
                    ref = (surah, aid)
                    words = tokens(source[ref])
                    index = seen.get(ref, 0)
                    counts = distributions[ref]
                    take = counts[index]
                    start = sum(counts[:index])
                    replacement = " ".join(words[start : start + take])
                    suffix = marker_suffix(old_text)
                    if suffix:
                        replacement = f"{replacement}\u00a0{suffix.lstrip()}" if replacement else suffix.lstrip()
                    new_segments.append([aid, replacement])
                    seen[ref] = index + 1
                new_page.append([2, surah, new_segments])
            else:
                raise ValueError(f"Tipo de línea desconocido: {kind}")
        pages.append(new_page)

    if set(seen) != set(source) or any(seen[r] != len(distributions[r]) for r in distributions):
        raise ValueError("No se consumieron exactamente todos los segmentos del Mushaf base")

    output = dict(current)
    output["source"] = "quran.json proporcionado por el usuario; texto nuevo con paginación Warsh conservada"
    output["credits"] = current.get("credits", "")
    output["pages"] = pages
    output_path.write_text(json.dumps(output, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Escrito {output_path}: {len(pages)} páginas, {len(source)} aleyas")


if __name__ == "__main__":
    if len(sys.argv) != 4:
        raise SystemExit("Uso: import_warsh_quran.py quran.json mushaf_warsh.json salida.json")
    main(*(Path(arg) for arg in sys.argv[1:]))
