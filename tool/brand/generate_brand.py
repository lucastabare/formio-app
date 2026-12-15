"""Genera la marca de Formio: SVG fuente y PNG derivados.

Uso (desde la raíz del repo):

    python -m venv .venv-brand
    .venv-brand/Scripts/pip install resvg-py fonttools      # en Linux/macOS: .venv-brand/bin/pip
    .venv-brand/Scripts/python tool/brand/generate_brand.py
    dart run flutter_launcher_icons
    dart run flutter_native_splash:create

La geometría del isotipo y del wordmark se define una sola vez acá. Se escriben
los SVG en assets/brand/ y cada PNG se renderiza desde su SVG con resvg (el
texto se convierte a trazos con fontTools, así los SVG no dependen de fuentes
instaladas).
"""

from __future__ import annotations

import pathlib

import resvg_py
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
BRAND = ROOT / "assets" / "brand"
RES = ROOT / "android" / "app" / "src" / "main" / "res"
FONT = ROOT / "assets" / "fonts" / "SpaceGrotesk-700.ttf"

# Carbon & Crimson
BG = "#09090B"
CARD = "#121215"
RED_1, RED_2, RED_3 = "#EF4444", "#B91C1C", "#7F1D1D"
RED_SHINE = "#F87171"
SILVER = "#E4E4E7"

# ---------------------------------------------------------------------------
# Isotipo: una "F" de dos barras paralelas en diagonal. Coordenadas en una
# caja de 100 x 100; la inclinación (SHEAR) es la misma para las dos barras.
# ---------------------------------------------------------------------------
SHEAR = 0.32  # desplazamiento en x por unidad de altura


def _shear(points: list[tuple[float, float]]) -> list[tuple[float, float]]:
    # x' = x + SHEAR * (100 - y): las barras se inclinan hacia la derecha.
    return [(x + SHEAR * (100 - y), y) for x, y in points]


# Barra superior: brazo largo con la punta cortada en diagonal.
BAR_TOP = _shear([(16, 12), (88, 12), (80, 34), (16, 34)])
# Barra inferior: brazo corto + fuste, paralela a la superior.
BAR_BOTTOM = _shear([(16, 44), (72, 44), (64, 64), (38, 64), (38, 90), (16, 90)])


def _center(bars: list[list[tuple[float, float]]]) -> list[list[tuple[float, float]]]:
    """Centra el conjunto en la caja de 100 x 100 según su caja real (la inclinación lo corre)."""
    xs = [x for b in bars for x, _ in b]
    ys = [y for b in bars for _, y in b]
    dx = 50 - (min(xs) + max(xs)) / 2
    dy = 50 - (min(ys) + max(ys)) / 2
    return [[(x + dx, y + dy) for x, y in b] for b in bars]


BARS = _center([BAR_TOP, BAR_BOTTOM])


def _poly(points: list[tuple[float, float]], scale: float = 1, dx: float = 0, dy: float = 0) -> str:
    return "M" + " L".join(f"{x * scale + dx:.2f} {y * scale + dy:.2f}" for x, y in points) + " Z"


def isotype_paths(scale: float, dx: float, dy: float) -> str:
    return " ".join(_poly(b, scale, dx, dy) for b in BARS)


def isotype_group(prefix: str, scale: float, dx: float, dy: float) -> str:
    """Las dos barras: relleno metálico + brillo por barra (cada barra su propio degradado)."""
    out = []
    for i, bar in enumerate(BARS):
        d = _poly(bar, scale, dx, dy)
        out.append(f'<path d="{d}" fill="url(#{prefix}metal)"/>')
        out.append(f'<path d="{d}" fill="url(#{prefix}shine{i})"/>')
    return "\n    ".join(out)


def shine_defs(prefix: str, scale: float, dy: float) -> str:
    """Un degradado de brillo por barra, en coordenadas absolutas (userSpaceOnUse)."""
    defs = []
    for i, bar in enumerate(BARS):
        ys = [y for _, y in bar]
        top, bottom = min(ys) * scale + dy, max(ys) * scale + dy
        stop = min(1.0, 22 * scale / max(1e-6, bottom - top))  # el brillo ocupa ~22 u desde arriba
        defs.append(
            f'<linearGradient id="{prefix}shine{i}" gradientUnits="userSpaceOnUse" x1="0" y1="{top:.2f}" x2="0" y2="{bottom:.2f}">'
            f'<stop offset="0" stop-color="{RED_SHINE}" stop-opacity="0.9"/>'
            f'<stop offset="{stop * 0.5:.3f}" stop-color="{RED_SHINE}" stop-opacity="0.25"/>'
            f'<stop offset="{stop:.3f}" stop-color="{RED_SHINE}" stop-opacity="0"/></linearGradient>'
        )
    return "\n    ".join(defs)


def metal_def(prefix: str) -> str:
    return f"""<linearGradient id="{prefix}metal" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="{RED_1}"/>
      <stop offset="0.55" stop-color="{RED_2}"/>
      <stop offset="1" stop-color="{RED_3}"/>
    </linearGradient>"""


def isotype_full(prefix: str, scale: float, dx: float, dy: float) -> tuple[str, str]:
    """(defs, cuerpo) del isotipo a color."""
    return metal_def(prefix) + "\n    " + shine_defs(prefix, scale, dy), isotype_group(prefix, scale, dx, dy)


# ---------------------------------------------------------------------------
# Texto a trazos (Space Grotesk Bold)
# ---------------------------------------------------------------------------
_font = TTFont(str(FONT))
_glyphs = _font.getGlyphSet()
_cmap = _font.getBestCmap()
_upm = _font["head"].unitsPerEm
_ascent = _font["hhea"].ascent
_cap = getattr(_font["OS/2"], "sCapHeight", 0) or int(_upm * 0.7)


def text_path(text: str, size: float, x: float, baseline: float, tracking: float = 0) -> tuple[str, float]:
    """Trazo SVG del texto y su ancho. `size` en px, `tracking` en px entre letras."""
    s = size / _upm
    pen = SVGPathPen(_glyphs)
    cursor = 0.0
    for ch in text:
        name = _cmap[ord(ch)]
        g = _glyphs[name]
        g.draw(TransformPen(pen, (s, 0, 0, -s, x + cursor, baseline)))
        cursor += g.width * s + tracking
    return pen.getCommands(), cursor - tracking


def cap_height(size: float) -> float:
    return _cap * size / _upm


# ---------------------------------------------------------------------------
# SVG
# ---------------------------------------------------------------------------
def svg(w: float, h: float, defs: str, body: str) -> str:
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w:g}" height="{h:g}" viewBox="0 0 {w:g} {h:g}">\n'
        f"  <defs>{defs}\n  </defs>\n  {body}\n</svg>\n"
    )


def isotype_svg() -> str:
    defs, body = isotype_full("i-", 1, 0, 0)
    return svg(100, 100, defs, body)


def wordmark_svg() -> str:
    """Isotipo + "Formio" en plata con un degradado sutil, horizontal."""
    h = 100
    size = 84  # cuerpo del texto
    gap = 16
    defs, iso = isotype_full("w-", 1, 0, 0)
    baseline = 50 + cap_height(size) / 2
    d, width = text_path("Formio", size, 100 + gap, baseline, tracking=-1.5)
    w = 100 + gap + width + 2
    defs += f"""
    <linearGradient id="w-silver" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#FAFAFA"/>
      <stop offset="0.55" stop-color="{SILVER}"/>
      <stop offset="1" stop-color="#A1A1AA"/>
    </linearGradient>"""
    return svg(w, h, defs, f'{iso}\n  <path d="{d}" fill="url(#w-silver)"/>')


def app_icon_svg() -> str:
    """1024: fondo #121215 con bordes redondeados y el isotipo."""
    n = 1024
    scale = 6.2
    off = (n - 100 * scale) / 2
    defs, iso = isotype_full("a-", scale, off, off)
    body = f'<rect width="{n}" height="{n}" rx="224" fill="{CARD}"/>\n  <rect x="1.5" y="1.5" width="{n - 3}" height="{n - 3}" rx="222.5" fill="none" stroke="#27272A" stroke-width="3"/>\n  {iso}'
    return svg(n, n, defs, body)


def adaptive_foreground_svg() -> str:
    """1024 (108 dp): el isotipo dentro de la zona segura (círculo de 66 dp ≈ 626 px)."""
    n = 1024
    scale = 4.3  # 430 px: la caja diagonal entra en el círculo seguro
    off = (n - 100 * scale) / 2
    defs, iso = isotype_full("f-", scale, off, off)
    return svg(n, n, defs, iso)


def adaptive_background_svg() -> str:
    return svg(1024, 1024, "", f'<rect width="1024" height="1024" fill="{BG}"/>')


def monochrome_svg(n: int, scale: float) -> str:
    """Silueta blanca sobre transparente (ícono monocromo / de notificación)."""
    off = (n - 100 * scale) / 2
    return svg(n, n, "", f'<path d="{isotype_paths(scale, off, off)}" fill="#FFFFFF"/>')


def splash_svg() -> str:
    """Isotipo + "FORMIO" con glow rojo sobre #09090B (pantalla de carga clásica)."""
    w, h = 800, 800
    scale = 3.4
    iso_x = (w - 100 * scale) / 2
    iso_y = 150
    defs, iso = isotype_full("s-", scale, iso_x, iso_y)
    size = 92
    text_d, tw = text_path("FORMIO", size, 0, 0, tracking=14)
    tx = (w - tw) / 2
    baseline = iso_y + 100 * scale + 70 + cap_height(size)
    text_d, _ = text_path("FORMIO", size, tx, baseline, tracking=14)
    defs += f"""
    <filter id="s-glow" x="-50%" y="-50%" width="200%" height="200%">
      <feGaussianBlur stdDeviation="26"/>
    </filter>
    <filter id="s-glow-text" x="-20%" y="-60%" width="140%" height="220%">
      <feGaussianBlur stdDeviation="14"/>
    </filter>
    <linearGradient id="s-silver" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#FAFAFA"/>
      <stop offset="1" stop-color="{SILVER}"/>
    </linearGradient>"""
    body = (
        f'<rect width="{w}" height="{h}" fill="{BG}"/>\n'
        f'  <path d="{isotype_paths(scale, iso_x, iso_y)}" fill="{RED_1}" opacity="0.55" filter="url(#s-glow)"/>\n'
        f'  {iso}\n'
        f'  <path d="{text_d}" fill="{RED_1}" opacity="0.6" filter="url(#s-glow-text)"/>\n'
        f'  <path d="{text_d}" fill="url(#s-silver)"/>'
    )
    return svg(w, h, defs, body)


def splash_android12_svg() -> str:
    """Android 12+: solo el ícono (1152 px, entra en el círculo de 768 px) con glow, fondo transparente."""
    n = 1152
    scale = 4.6
    off = (n - 100 * scale) / 2
    defs, iso = isotype_full("t-", scale, off, off)
    defs += """
    <filter id="t-glow" x="-50%" y="-50%" width="200%" height="200%">
      <feGaussianBlur stdDeviation="34"/>
    </filter>"""
    body = f'<path d="{isotype_paths(scale, off, off)}" fill="{RED_1}" opacity="0.5" filter="url(#t-glow)"/>\n  {iso}'
    return svg(n, n, defs, body)


def splash_branding_svg() -> str:
    """Texto "FORMIO" con glow, para el branding inferior del splash (Android 12+ y anteriores)."""
    size = 64
    d, tw = text_path("FORMIO", size, 0, 0, tracking=10)
    pad = 40
    w = tw + pad * 2
    h = cap_height(size) + pad * 2
    d, _ = text_path("FORMIO", size, pad, pad + cap_height(size), tracking=10)
    defs = f"""
    <filter id="b-glow" x="-20%" y="-60%" width="140%" height="220%">
      <feGaussianBlur stdDeviation="10"/>
    </filter>"""
    body = f'<path d="{d}" fill="{RED_1}" opacity="0.6" filter="url(#b-glow)"/>\n  <path d="{d}" fill="{SILVER}"/>'
    return svg(round(w), round(h), defs, body)


# ---------------------------------------------------------------------------
def render(svg_text: str, png: pathlib.Path, width: int | None = None) -> None:
    kwargs = {"svg_string": svg_text}
    if width:
        kwargs["width"] = width
    data = resvg_py.svg_to_bytes(**kwargs)
    png.parent.mkdir(parents=True, exist_ok=True)
    png.write_bytes(bytes(data))


def write(name: str, text: str) -> str:
    (BRAND / name).write_text(text, encoding="utf-8", newline="\n")
    return text


def main() -> None:
    BRAND.mkdir(parents=True, exist_ok=True)
    write("formio_isotipo.svg", isotype_svg())
    write("formio_wordmark.svg", wordmark_svg())

    render(write("app_icon.svg", app_icon_svg()), BRAND / "app_icon.png")
    render(write("app_icon_foreground.svg", adaptive_foreground_svg()), BRAND / "app_icon_foreground.png")
    render(write("app_icon_background.svg", adaptive_background_svg()), BRAND / "app_icon_background.png")
    # Monocromo de Android 13+: misma zona segura que el foreground.
    render(write("app_icon_monochrome.svg", monochrome_svg(1024, 4.3)), BRAND / "app_icon_monochrome.png")
    # Notificación: silueta blanca, con ~2 dp de margen en un lienzo de 24 dp.
    notif = write("notification_icon.svg", monochrome_svg(96, 0.86))
    render(notif, BRAND / "notification_icon.png")
    for density, px in {"mdpi": 24, "hdpi": 36, "xhdpi": 48, "xxhdpi": 72, "xxxhdpi": 96}.items():
        render(notif, RES / f"drawable-{density}" / "ic_stat_formio.png", width=px)

    render(write("splash.svg", splash_svg()), BRAND / "splash.png")
    render(write("splash_android12.svg", splash_android12_svg()), BRAND / "splash_android12.png")
    render(write("splash_branding.svg", splash_branding_svg()), BRAND / "splash_branding.png")
    print("Marca generada en", BRAND)


if __name__ == "__main__":
    main()
