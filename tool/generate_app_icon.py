#!/usr/bin/env python3
"""Genera el icono de la app (Android) a partir de tool/app_icon_source.png.

  python3 tool/generate_app_icon.py

Crea, en android/app/src/main/res:
  - mipmap-*dpi/ic_launcher.png              icono clásico (Android < 8), esquinas redondeadas
  - mipmap-*dpi/ic_launcher_foreground.png   capa frontal del icono adaptativo (Android 8+)
  - mipmap-*dpi/ic_launcher_background.png   capa de fondo del icono adaptativo
  - mipmap-anydpi-v26/ic_launcher.xml        define el icono adaptativo

La zona visible de un icono adaptativo es el centro de 72 dp sobre 108 dp (2/3). La ilustración
completa se reduce a esa zona para que ninguna máscara (círculo, cuadrado redondeado, lágrima…)
recorte el arco ni el libro; el fondo es la misma imagen ampliada y desenfocada, sin costuras.
"""
import pathlib
from PIL import Image, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / 'tool' / 'app_icon_source.png'
RES = ROOT / 'android' / 'app' / 'src' / 'main' / 'res'

LEGACY = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
LAYER = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}
SAFE = 72 / 108  # fracción del lienzo que siempre se ve


def rounded(img: Image.Image, radius_frac: float = 0.2) -> Image.Image:
    s = img.size[0]
    scale = 4  # máscara supermuestreada para bordes suaves
    mask = Image.new('L', (s * scale, s * scale), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, s * scale - 1, s * scale - 1), radius=int(s * scale * radius_frac), fill=255)
    mask = mask.resize((s, s), Image.LANCZOS)
    out = img.convert('RGBA')
    out.putalpha(mask)
    return out


def main() -> None:
    art = Image.open(SRC).convert('RGB')
    for dens, px in LEGACY.items():
        d = RES / f'mipmap-{dens}'
        d.mkdir(parents=True, exist_ok=True)
        rounded(art.resize((px, px), Image.LANCZOS)).save(d / 'ic_launcher.png', optimize=True)

    for dens, px in LAYER.items():
        d = RES / f'mipmap-{dens}'
        d.mkdir(parents=True, exist_ok=True)
        # fondo: la ilustración ampliada y muy desenfocada
        bg = art.resize((px, px), Image.LANCZOS).filter(ImageFilter.GaussianBlur(px * 0.06))
        bg.convert('RGB').save(d / 'ic_launcher_background.png', optimize=True)
        # frente: la ilustración completa dentro de la zona segura
        inner = round(px * SAFE)
        fg = Image.new('RGBA', (px, px), (0, 0, 0, 0))
        off = (px - inner) // 2
        fg.paste(art.resize((inner, inner), Image.LANCZOS).convert('RGBA'), (off, off))
        fg.save(d / 'ic_launcher_foreground.png', optimize=True)

    any26 = RES / 'mipmap-anydpi-v26'
    any26.mkdir(parents=True, exist_ok=True)
    (any26 / 'ic_launcher.xml').write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@mipmap/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '</adaptive-icon>\n', encoding='utf-8')
    print('Icono generado en', RES)


if __name__ == '__main__':
    main()
