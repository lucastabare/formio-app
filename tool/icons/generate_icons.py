"""Genera las fuentes de íconos estáticas de Formio a partir de Material Symbols Rounded.

Por qué existe
--------------
Material Symbols es una fuente *variable* (ejes FILL, wght, GRAD, opsz). Al
compilar el APK en release, el tree-shaking de íconos de Flutter recorta la
fuente y deja corrupta la tabla `gvar` (las variaciones): en el teléfono los
íconos sin relleno no se dibujaban (bug de la bottom bar). Con dos fuentes
*estáticas* (sin `gvar`), el recorte no tiene nada que romper.

Qué genera
----------
- assets/fonts/FormioSymbols-Outline.ttf  (FILL 0, wght 400, opsz 24)
- assets/fonts/FormioSymbols-Filled.ttf   (FILL 1, wght 500, opsz 24)
- lib/core/theme/formio_symbols.dart      (constantes `Sym.x` y `SymFilled.x`)

Solo entran los íconos que usa el código (`Sym.nombre` / `SymFilled.nombre` en
lib/ y test/) más los de EXTRA. Para agregar uno: usalo en el código (o sumalo a
EXTRA) y volvé a correr el script.

Uso (desde la raíz del repo):
    dart pub cache add material_symbols_icons --version 4.2960.0
    python -m venv .venv-icons && .venv-icons/Scripts/pip install fonttools
    .venv-icons/Scripts/python tool/icons/generate_icons.py
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = Path(__file__).resolve().parents[2]

# Íconos que no aparecen literalmente en el código pero conviene tener.
EXTRA = ["image"]


PACKAGE_VERSION = "4.2960.0"


def package_dir() -> Path:
    """La fuente variable sale del paquete material_symbols_icons en el pub cache
    (la app ya no depende de él). Si falta: dart pub cache add material_symbols_icons --version 4.2960.0"""
    import os

    caches = [os.environ.get("PUB_CACHE"), str(Path(os.environ.get("LOCALAPPDATA", "")) / "Pub" / "Cache"), str(Path.home() / ".pub-cache")]
    for c in caches:
        if not c:
            continue
        p = Path(c) / "hosted" / "pub.dev" / f"material_symbols_icons-{PACKAGE_VERSION}"
        if (p / "lib" / "fonts" / "MaterialSymbolsRounded.ttf").exists():
            return p
    sys.exit(f"Falta material_symbols_icons {PACKAGE_VERSION} en el pub cache: dart pub cache add material_symbols_icons --version {PACKAGE_VERSION}")


def camel_to_snake(name: str) -> str:
    return re.sub(r"(?<!^)(?=[A-Z])", "_", name).lower()


def snake_to_camel(name: str) -> str:
    head, *rest = name.split("_")
    return head + "".join(w[:1].upper() + w[1:] for w in rest)


def used_names() -> list[str]:
    names: set[str] = set(EXTRA)
    pattern = re.compile(r"\bSym(?:Filled)?\.([a-z][A-Za-z0-9]*)")
    for folder in ("lib", "test"):
        for f in (ROOT / folder).rglob("*.dart"):
            if f.name == "formio_symbols.dart":
                continue
            names.update(pattern.findall(f.read_text(encoding="utf-8")))
    return sorted(names)


def codepoints(pkg: Path) -> dict[str, int]:
    out: dict[str, int] = {}
    rx = re.compile(r"static const IconData (\w+)\s*=\s*IconData\(\s*(0x[0-9a-fA-F]+)")
    for f in (pkg / "lib").rglob("*.dart"):
        for name, cp in rx.findall(f.read_text(encoding="utf-8")):
            if name.endswith("_rounded"):
                out[name.removesuffix("_rounded")] = int(cp, 16)
    return out


def build_font(src: Path, cps: list[int], fill: int, weight: int, family: str, dest: Path) -> None:
    font = TTFont(src)
    # Primero recortar (conserva las variaciones de forma consistente) y después fijar los ejes.
    opts = subset.Options()
    opts.layout_features = []  # sin ligaduras: se usa por codepoint
    opts.name_IDs = ["*"]
    opts.notdef_outline = True
    sub = subset.Subsetter(opts)
    sub.populate(unicodes=cps)
    sub.subset(font)
    static = instantiateVariableFont(font, {"FILL": fill, "wght": weight, "GRAD": 0, "opsz": 24})
    for rec in static["name"].names:
        if rec.nameID in (1, 4, 16):
            rec.string = family
        elif rec.nameID == 6:
            rec.string = family.replace(" ", "")
    static.save(dest)


def main() -> None:
    pkg = package_dir()
    src = pkg / "lib" / "fonts" / "MaterialSymbolsRounded.ttf"
    table = codepoints(pkg)
    names = used_names()
    missing = [n for n in names if camel_to_snake(n) not in table]
    if missing:
        sys.exit(f"No existen en Material Symbols Rounded: {missing}")
    icons = {n: table[camel_to_snake(n)] for n in names}

    fonts = ROOT / "assets" / "fonts"
    build_font(src, list(icons.values()), 0, 400, "FormioSymbols", fonts / "FormioSymbols-Outline.ttf")
    build_font(src, list(icons.values()), 1, 500, "FormioSymbolsFilled", fonts / "FormioSymbols-Filled.ttf")

    lines = [
        "// GENERADO por tool/icons/generate_icons.py — no editar a mano.",
        "// Material Symbols Rounded (Apache 2.0) en dos fuentes estáticas: contorno y relleno.",
        "// ignore_for_file: constant_identifier_names",
        "",
        "import 'package:flutter/widgets.dart';",
        "",
        "/// Íconos de contorno (estado normal / inactivo).",
        "abstract final class Sym {",
    ]
    lines += [f"  static const {n} = IconData(0x{cp:x}, fontFamily: 'FormioSymbols');" for n, cp in icons.items()]
    lines += ["}", "", "/// Los mismos íconos, rellenos (estado activo).", "abstract final class SymFilled {"]
    lines += [f"  static const {n} = IconData(0x{cp:x}, fontFamily: 'FormioSymbolsFilled');" for n, cp in icons.items()]
    lines += [
        "}",
        "",
        "/// Versión rellena de cada ícono de [Sym], por codepoint.",
        "const symFilledByCodePoint = <int, IconData>{",
    ]
    lines += [f"  0x{cp:x}: SymFilled.{n}," for n, cp in icons.items()]
    lines += ["};", ""]
    (ROOT / "lib" / "core" / "theme" / "formio_symbols.dart").write_text("\n".join(lines), encoding="utf-8")
    print(f"{len(icons)} íconos -> FormioSymbols-Outline.ttf, FormioSymbols-Filled.ttf, formio_symbols.dart")


if __name__ == "__main__":
    main()
