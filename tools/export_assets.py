"""Exports the painted art as clean files for other apps: no text, transparent, fixed sizes.

    python -I tools/export_assets.py temp

- assets/icons/sheets/NN-<scope>.png: one sheet per scope (the sections of make_catalog.py),
  every one 1024 x 1024, an 8 x 8 grid of 128 x 128 cells filled left to right, top to bottom;
  icons cut again from the source sheets in temp/novos at twice the game's size.
- assets/backgrounds/talents/bg_<class>.png (2048 x 1024) and
  assets/backgrounds/groupfinder/cat_<category>.png (1024 x 128): the game's files as PNG.
- a README.md in each folder with the order of the files and cells.

Needs the source sheets of temp/novos (not in git) for the icons. Plain Python, no Pillow.
"""

import os
import struct
import sys
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import import_icon_sheets as sheets  # noqa: E402
import make_catalog as catalog  # noqa: E402

ROOT = catalog.ROOT
CELL, COLS, ROWS, MARGIN = 128, 8, 8, 4


def write_png(path, width, height, rgba):
    raw = b"".join(b"\0" + bytes(rgba[y * width * 4:(y + 1) * width * 4]) for y in range(height))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def cut_icons(source):
    """Every icon of SHEETS at CELL px, as straight RGBA bytes, by its importer name (a later
    sheet replaces an earlier one, as in the game)."""
    icons = {}
    for file, cols, rows, names in sheets.SHEETS:
        path = os.path.join(source, file)
        if not os.path.exists(path):
            print("skip (no sheet):", file)
            continue
        width, height, rgba = sheets.read_png(path)
        cell_w, cell_h = width / cols, height / rows
        groups = {}
        for piece in sheets.pieces(width, height, rgba):
            x0, y0, x1, y1 = piece[1]
            if min(x1 - x0, y1 - y0) < 12 and len(piece[0]) < 600:
                continue
            cx, cy = piece[2]
            groups.setdefault(int(cy // cell_h) * cols + int(cx // cell_w), []).append(piece)
        for cell, name in enumerate(names):
            if name is None or cell not in groups:
                continue
            side, square = sheets.icon_from(width, rgba, groups[cell])
            fill = sheets.FILL.get(name)
            inner = round(CELL * fill) if fill else CELL - MARGIN * 2
            art = sheets.shrink(side, square, inner)
            offset = (CELL - inner) // 2
            out = bytearray(CELL * CELL * 4)
            for y in range(inner):
                for x in range(inner):
                    r, g, b, a = art[y * inner + x]
                    if a < 0.5:
                        continue
                    f = 255.0 / a
                    p = ((y + offset) * CELL + x + offset) * 4
                    out[p:p + 4] = bytes((min(255, round(r * f)), min(255, round(g * f)), min(255, round(b * f)),
                                          min(255, round(a))))
            icons[os.path.normpath(os.path.join("Map", name)).replace("\\", "/")] = out
        print("  cut", file)
    return icons


def from_game(path):
    """The game's 64 px TGA of an icon at CELL px (bilinear, premultiplied), straight RGBA."""
    w, h, bgra = catalog.read_tga(os.path.join(ROOT, path + ".tga"))

    def px(x, y):
        x, y = min(w - 1, max(0, x)), min(h - 1, max(0, y))
        p = (y * w + x) * 4
        a = bgra[p + 3] / 255
        return (bgra[p + 2] * a, bgra[p + 1] * a, bgra[p] * a, bgra[p + 3])
    out = bytearray(CELL * CELL * 4)
    for y in range(CELL):
        for x in range(CELL):
            sx, sy = (x + 0.5) * w / CELL - 0.5, (y + 0.5) * h / CELL - 0.5
            x0, y0 = int(sx // 1), int(sy // 1)
            fx, fy = sx - x0, sy - y0
            acc = [0.0] * 4
            for dx, dy, wt in ((0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)):
                for c, v in enumerate(px(x0 + dx, y0 + dy)):
                    acc[c] += v * wt
            if acc[3] >= 0.5:
                f = 255.0 / acc[3]
                out[(y * CELL + x) * 4:(y * CELL + x) * 4 + 4] = bytes(
                    (min(255, round(acc[0] * f)), min(255, round(acc[1] * f)), min(255, round(acc[2] * f)), round(acc[3])))
    return out


def slug(text):
    text = catalog.strip_accents(text).lower().replace(",", "")
    return "-".join(text.split())


def export_icons(source):
    icons = cut_icons(source)
    folder = os.path.join(ROOT, "assets", "icons", "sheets")
    lines = [
        "# Ícones em folhas limpas",
        "",
        "Uma folha por escopo, para usar em outros apps: PNG com transparência, sem texto, **todas",
        "com 1024 x 1024**, numa grade de 8 x 8 células de **128 x 128** (o dobro do tamanho do jogo).",
        "As células são preenchidas da esquerda para a direita e de cima para baixo; as que sobram",
        "ficam vazias. Cada ícone ocupa a célula com 4 px de margem.",
        "",
        "Geradas por `python -I tools/export_assets.py temp`, a partir das folhas-fonte em",
        "`temp/novos/` (fora do git). A grade com nomes e números está em [../icons.png](../icons.png).",
        "",
    ]
    upscaled = []
    for index, (title, usage, _, paths) in enumerate(catalog.icon_sections(), 1):
        file = "%02d-%s.png" % (index, slug(title))
        if len(paths) > COLS * ROWS:
            raise SystemExit(title + ": more icons than cells")
        canvas = bytearray(COLS * CELL * ROWS * CELL * 4)
        for i, path in enumerate(paths):
            art = icons.get(path)
            if art is None:
                print("  ! no source sheet for %s: the game's file, enlarged" % path)
                art = from_game(path)
                upscaled.append(path)
            ox, oy = (i % COLS) * CELL, (i // COLS) * CELL
            for y in range(CELL):
                start = ((oy + y) * COLS * CELL + ox) * 4
                canvas[start:start + CELL * 4] = art[y * CELL * 4:(y + 1) * CELL * 4]
        write_png(os.path.join(folder, file), COLS * CELL, ROWS * CELL, canvas)
        lines += ["## [%s](%s)" % (title, file), "", usage, "",
                  "| Célula | Linha, coluna | Ícone | Arquivo do jogo |", "|---|---|---|---|"]
        for i, path in enumerate(paths):
            lines.append("| %d | %d, %d | %s | `%s.tga` |" % (i + 1, i // COLS + 1, i % COLS + 1,
                                                             os.path.basename(path), path))
        lines.append("")
        print("  ", file, len(paths))
    if upscaled:
        lines += ["## Sem folha-fonte", "",
                  "Estes vieram do arquivo do jogo (64 x 64) ampliado, porque a folha-fonte se perdeu; ficam",
                  "menos nítidos que os outros:", ""] + ["- `%s.tga`" % p for p in upscaled] + [""]
    catalog.write_text(os.path.join(folder, "README.md"), lines)


def export_backgrounds():
    base = os.path.join(ROOT, "assets", "backgrounds")
    groups = [
        ("talents", "Talentos", [("Media/Talents/bg_%s" % key, "%s (%s)" % (name, specs)) for key, name, specs in catalog.CLASSES]),
        ("groupfinder", "Procurando grupo", [("Media/GroupFinder/cat_%s" % key, "%s (categoryID %d)" % (name, cid)) for key, name, cid in catalog.LFG]),
    ]
    for folder, title, items in groups:
        lines = ["# Fundos: " + title, "",
                 "Os arquivos do jogo em PNG, sem texto, todos do mesmo tamanho dentro desta pasta.",
                 "Gerados por `python -I tools/export_assets.py`. Mais detalhes em [../README.md](../README.md).",
                 "", "| Arquivo | Conteúdo | Tamanho |", "|---|---|---|"]
        for path, what in items:
            w, h, bgra = catalog.read_tga(os.path.join(ROOT, path + ".tga"))
            rgba = bytearray(bgra)
            rgba[0::4], rgba[2::4] = bgra[2::4], bgra[0::4]
            name = os.path.basename(path) + ".png"
            write_png(os.path.join(base, folder, name), w, h, rgba)
            lines.append("| [%s](%s) | %s | %d x %d |" % (name, name, what, w, h))
        lines.append("")
        catalog.write_text(os.path.join(base, folder, "README.md"), lines)
        print("  backgrounds/%s: %d" % (folder, len(items)))


if __name__ == "__main__":
    export_backgrounds()
    export_icons(sys.argv[1] if len(sys.argv) > 1 else "temp")
