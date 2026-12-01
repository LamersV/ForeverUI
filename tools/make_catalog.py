"""Builds the art catalog in assets/: a grid of every painted icon and of the backgrounds, each
with its Markdown guide. It reads the game's own TGA files (what the addon draws), so run it after
an import:

    python -I tools/make_catalog.py

writes assets/icons/icons.png + README.md and assets/backgrounds/backgrounds.png + README.md.
Plain Python, no Pillow needed. Nothing in assets/ is loaded by the game.
"""

import os
import struct
import sys
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import import_icon_sheets as sheets  # noqa: E402
import import_art as art  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# --- a 5 x 7 pixel font (uppercase, digits, a few signs) -----------------------------------------
GLYPHS = {
    "A": "01110 10001 10001 11111 10001 10001 10001", "B": "11110 10001 10001 11110 10001 10001 11110",
    "C": "01110 10001 10000 10000 10000 10001 01110", "D": "11110 10001 10001 10001 10001 10001 11110",
    "E": "11111 10000 10000 11110 10000 10000 11111", "F": "11111 10000 10000 11110 10000 10000 10000",
    "G": "01110 10001 10000 10111 10001 10001 01111", "H": "10001 10001 10001 11111 10001 10001 10001",
    "I": "01110 00100 00100 00100 00100 00100 01110", "J": "00111 00010 00010 00010 00010 10010 01100",
    "K": "10001 10010 10100 11000 10100 10010 10001", "L": "10000 10000 10000 10000 10000 10000 11111",
    "M": "10001 11011 10101 10101 10001 10001 10001", "N": "10001 10001 11001 10101 10011 10001 10001",
    "O": "01110 10001 10001 10001 10001 10001 01110", "P": "11110 10001 10001 11110 10000 10000 10000",
    "Q": "01110 10001 10001 10001 10101 10010 01101", "R": "11110 10001 10001 11110 10100 10010 10001",
    "S": "01111 10000 10000 01110 00001 00001 11110", "T": "11111 00100 00100 00100 00100 00100 00100",
    "U": "10001 10001 10001 10001 10001 10001 01110", "V": "10001 10001 10001 10001 10001 01010 00100",
    "W": "10001 10001 10001 10101 10101 10101 01010", "X": "10001 10001 01010 00100 01010 10001 10001",
    "Y": "10001 10001 01010 00100 00100 00100 00100", "Z": "11111 00001 00010 00100 01000 10000 11111",
    "0": "01110 10001 10011 10101 11001 10001 01110", "1": "00100 01100 00100 00100 00100 00100 01110",
    "2": "01110 10001 00001 00010 00100 01000 11111", "3": "11111 00010 00100 00010 00001 10001 01110",
    "4": "00010 00110 01010 10010 11111 00010 00010", "5": "11111 10000 11110 00001 00001 10001 01110",
    "6": "00110 01000 10000 11110 10001 10001 01110", "7": "11111 00001 00010 00100 01000 01000 01000",
    "8": "01110 10001 10001 01110 10001 10001 01110", "9": "01110 10001 10001 01111 00001 00010 01100",
    "_": "00000 00000 00000 00000 00000 00000 11111", "-": "00000 00000 00000 11111 00000 00000 00000",
    "/": "00001 00010 00010 00100 01000 01000 10000", ".": "00000 00000 00000 00000 00000 01100 01100",
    "#": "01010 01010 11111 01010 11111 01010 01010", "(": "00010 00100 01000 01000 01000 00100 00010",
    ")": "01000 00100 00010 00010 00010 00100 01000", ":": "00000 01100 01100 00000 01100 01100 00000",
    " ": "00000 00000 00000 00000 00000 00000 00000",
}

BG = (22, 19, 17)
CELL_BG = (34, 30, 27)
TITLE = (230, 192, 96)
TEXT = (200, 190, 175)
DIM = (130, 120, 108)


class Canvas:
    def __init__(self, width, height):
        self.w, self.h = width, height
        self.px = bytearray(bytes(BG) * (width * height))

    def rect(self, x, y, w, h, color):
        for yy in range(max(0, y), min(self.h, y + h)):
            start = (yy * self.w + max(0, x)) * 3
            self.px[start:start + max(0, min(self.w, x + w) - max(0, x)) * 3] = bytes(color) * max(0, min(self.w, x + w) - max(0, x))

    def text(self, x, y, string, color, scale=1):
        for ch in string.upper():
            rows = GLYPHS.get(ch, GLYPHS[" "]).split()
            for ry, row in enumerate(rows):
                for rx, bit in enumerate(row):
                    if bit == "1":
                        self.rect(x + rx * scale, y + ry * scale, scale, scale, color)
            x += 6 * scale

    def blit(self, x, y, w, h, bgra, scale=1, under=CELL_BG):
        """A 32-bit top-left BGRA picture of w x h, shrunk by `scale` (box filter), over `under`."""
        for ty in range(h // scale):
            for tx in range(w // scale):
                acc = [0.0, 0.0, 0.0]
                for dy in range(scale):
                    for dx in range(scale):
                        p = ((ty * scale + dy) * w + tx * scale + dx) * 4
                        a = bgra[p + 3] / 255
                        for c in range(3):
                            acc[c] += bgra[p + 2 - c] * a + under[c] * (1 - a)
                q = ((y + ty) * self.w + x + tx) * 3
                self.px[q:q + 3] = bytes(int(v / scale / scale) for v in acc)

    def save(self, path):
        raw = b"".join(b"\0" + bytes(self.px[y * self.w * 3:(y + 1) * self.w * 3]) for y in range(self.h))

        def chunk(kind, data):
            return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", self.w, self.h, 8, 2, 0, 0, 0))
                    + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def read_tga(path):
    data = open(path, "rb").read()
    w, h = struct.unpack("<HH", data[12:16])
    if data[2] != 2 or data[16] != 32:
        raise ValueError(path + ": needs an uncompressed 32-bit TGA")
    body = data[18 + data[0]:18 + data[0] + w * h * 4]
    if not data[17] & 0x20:  # bottom-left origin: flip
        body = b"".join(body[(h - 1 - y) * w * 4:(h - y) * w * 4] for y in range(h))
    return w, h, body


# --- icons ---------------------------------------------------------------------------------------
# (title, where the addon uses them, prompt, the importer's list)
SECTIONS = [
    ("Rastreamento, minimapa e addons", "Menu de rastreamento do minimapa, botões do minimapa, ícones dos addons e a seta do jogador.", "42-ui-icons", sheets.UI_A + sheets.UI_B),
    ("Mapa 3D", "Botão \"Mapa 3D\" na coluna de botões do mapa-múndi (as imagens do minimapa em qualquer zoom).", "66-map3d", sheets.MAP3D),
    ("Marcadores do mapa", "Marcadores que o jogador põe no mapa (Markers.lua guarda pelo número: a ordem é fixa).", "42-ui-icons", sheets.UI_C),
    ("Pinos do mapa", "Pinos do mapa-múndi e do minimapa: voos, masmorras, transportes, raros, convergências.", "24-original-icons", sheets.TINY_A + sheets.TINY_B),
    ("Missões", "Pinos de missão no mapa e no minimapa (disponível, entregar, diária, objetivos).", "53-quest-icons", sheets.QUESTS),
    ("Morte", "Cemitério (curandeiro espiritual) e lápide do corpo no mapa.", "51-death-pin-icons", sheets.DEATH),
    ("HUD", "Botões das bolsas e do banco (ordenar, comprar espaço, banco) e o de sair do voo.", "04-hud-icons", sheets.HUD),
    ("Brilho de objetos", "Categorias do Hub Glow (minério, erva, missão, baú, boia, saque, outro).", "43-glow-category-icons", sheets.GLOW),
    ("Janela do personagem", "Sub-abas da janela do personagem.", "44-character-tab-icons", sheets.CHARACTER),
    ("Abas laterais das janelas", "Abas do personagem, mapa, grupo, correio, legado, guilda, coleções e profissões.", "45-window-tab-icons", sheets.TABS_A + sheets.TABS_B + sheets.TABS_C),
    ("Micromenu", "Botões do micromenu.", "46-micro-menu-icons", sheets.MICRO),
    ("Feitiços de profissão", "Feitiços secundários das profissões (desencantar, fundir, rastrear...).", "47-profession-spell-icons", sheets.PROF_SPELLS),
    ("Espaços de equipamento", "Espaços vazios da janela do personagem.", "48 e 55-equipment-slot-icons", sheets.SLOTS + sheets.SLOTS_B),
    ("Classes e papéis", "Ícones de classe e de papel (tanque, cura, dano) nas listas e quadros.", "49-class-icons", sheets.CLASSES),
    ("Bolsas", "Barra de bolsas: mochila, chaveiro, reagentes, banco.", "50-bag-bar-icons", sheets.BAGS),
    ("Vendedor", "Abas e botões da janela do vendedor.", "52-merchant-icons", sheets.MERCHANT),
    ("Casa de leilões", "Abas da casa de leilões.", "54-auction-icons", sheets.AUCTION),
    ("Treinamento", "Aba \"O que treinar\" do grimório.", "56-training-icon", sheets.TRAINING),
    ("Diálogo", "Janela de diálogo: etiquetas de missão, conversa, livro, carta, placa.", "57-dialogue-icons", sheets.DIALOGUE),
    ("Procurando grupo", "Papéis (tanque, cura, dano) e \"aceita novatos\" no topo do Procurando grupo.", "62-groupfinder-roles", sheets.GROUPFINDER),
    ("Especializações", "Cabeçalho de cada árvore na janela de talentos.", "59-spec-icons", sheets.SPECS_A + sheets.SPECS_B + sheets.SPECS_C),
    ("Páginas da janela do personagem", "Abas nossas abaixo das do jogo: livro-caixa, Personagens, Runs de masmorra e Coleta.", "69-ledger-tab e 72-character-pages", sheets.LEDGER_TAB + sheets.CHAR_PAGES),
    ("Item travado", "Cadeado no canto de um item travado nas bolsas (Alt+clique direito).", "71-lock", sheets.LOCK),
]

COLS, CELL_W, CELL_H, PAD = 8, 172, 104, 6


def icon_sections():
    """Each section's icons as (path from ForeverUI, file); a path written again later (the redone
    quest pins) only in its last section; files not there skipped."""
    last = {}
    for index, (_, _, _, names) in enumerate(SECTIONS):
        for name in names:
            if name:
                last[name] = index
    out = []
    for index, (title, usage, prompt, names) in enumerate(SECTIONS):
        icons = []
        for name in names:
            if not name or last[name] != index:
                continue
            path = os.path.normpath(os.path.join("Map", name)).replace("\\", "/")
            if os.path.exists(os.path.join(ROOT, path + ".tga")):
                icons.append(path)
        if icons:
            out.append((title, usage, prompt, icons))
    return out


def build_icons():
    sections = icon_sections()
    width = PAD + COLS * (CELL_W + PAD)
    height = PAD
    for _, _, _, icons in sections:
        height += 30 + ((len(icons) + COLS - 1) // COLS) * (CELL_H + PAD)
    canvas = Canvas(width, height)
    y, number, rows = PAD, 0, []
    seen = [os.path.basename(p) for _, _, _, icons in sections for p in icons]
    shared = {name for name in seen if seen.count(name) > 1}
    for title, usage, prompt, icons in sections:
        canvas.text(PAD + 4, y + 8, strip_accents(title), TITLE, 2)
        y += 30
        for i, path in enumerate(icons):
            number += 1
            x = PAD + (i % COLS) * (CELL_W + PAD)
            cy = y + (i // COLS) * (CELL_H + PAD)
            canvas.rect(x, cy, CELL_W, CELL_H, CELL_BG)
            w, h, body = read_tga(os.path.join(ROOT, path + ".tga"))
            canvas.blit(x + (CELL_W - w) // 2, cy + 8, w, h, body)
            canvas.text(x + 4, cy + 4, "#%d" % number, DIM)
            label = os.path.basename(path)
            if label in shared:  # the same name in two folders: say which
                label = os.path.basename(os.path.dirname(path)) + "/" + label
                if label.lower().startswith("media/"):
                    label = path.split("/")[0] + "/" + os.path.basename(path)
            canvas.text(x + (CELL_W - 6 * len(label)) // 2, cy + 82, label[:28], TEXT)
            rows.append((number, title, path))
        y += ((len(icons) + COLS - 1) // COLS) * (CELL_H + PAD)
    canvas.save(os.path.join(ROOT, "assets", "icons", "icons.png"))

    lines = [
        "# Ícones do ForeverUI",
        "",
        "Todos os ícones pintados que o addon usa, numa grade só: [icons.png](icons.png). O número de",
        "cada célula (`#n`) é o da tabela abaixo. Este catálogo é só referência: o jogo não lê nada de",
        "`assets/`.",
        "",
        "- Os arquivos que o jogo carrega são os `.tga` (64 x 64, 32 bits) nos caminhos da tabela.",
        "- Eles vêm de folhas PNG geradas por IA (em `temp/arte/`, fora do git), cortadas por",
        "  `tools/import_icon_sheets.py`; os prompts ficam em `temp/prompts/icons/`.",
        "- Para trocar um ícone: gere a folha de novo, salve em `temp/arte/` com o mesmo nome, rode",
        "  `python -I tools/import_icon_sheets.py temp` e depois `python -I tools/make_catalog.py`",
        "  para atualizar este catálogo.",
        "- Arquivo novo de mídia pede reiniciar o jogo; arquivo trocado, só `/reload`.",
        "",
        "Total: %d ícones." % number,
        "",
        "Versão limpa para outros apps (uma folha por escopo, 1024 x 1024, células de 128 px, sem",
        "texto): [sheets/](sheets/README.md), gerada por `python -I tools/export_assets.py temp`.",
        "",
    ]
    for title, usage, prompt, icons in sections:
        lines += ["## " + title, "", usage + " Prompt: `" + prompt + "`.", "", "| # | Arquivo |", "|---|---|"]
        for n, t, path in rows:
            if t == title:
                lines.append("| %d | `%s.tga` |" % (n, path))
        lines.append("")
    write_text(os.path.join(ROOT, "assets", "icons", "README.md"), lines)
    print("assets/icons: %d icons" % number)


# --- backgrounds ---------------------------------------------------------------------------------
CLASSES = [("warrior", "Guerreiro", "Armas, Fúria, Proteção"), ("paladin", "Paladino", "Sagrado, Proteção, Retribuição"),
           ("hunter", "Caçador", "Domínio das Feras, Precisão, Sobrevivência"),
           ("rogue", "Ladino", "Assassinato, Combate, Subterfúgio"), ("priest", "Sacerdote", "Disciplina, Sagrado, Sombra"),
           ("shaman", "Xamã", "Elemental, Aperfeiçoamento, Restauração"), ("mage", "Mago", "Arcano, Fogo, Gelo"),
           ("warlock", "Bruxo", "Suplício, Demonologia, Destruição"), ("druid", "Druida", "Equilíbrio, Feral, Restauração")]
LFG = [("dungeons", "Masmorras", 2), ("quests", "Missões e Áreas", 116), ("battlegrounds", "Campos de Batalha", 118),
       ("custom", "Personalizado", 120)]


def build_backgrounds():
    tw, th, gap = 512, 256, 10
    width = gap + 3 * (tw + gap)
    height = gap + 30 + 3 * (th + 24 + gap) + 30 + len(LFG) * (128 + 24 + gap)
    canvas = Canvas(width, height)
    y = gap
    canvas.text(gap + 4, y + 8, "TALENTOS (MEDIA/TALENTS)", TITLE, 2)
    y += 30
    for i, (key, name, _) in enumerate(CLASSES):
        x = gap + (i % 3) * (tw + gap)
        cy = y + (i // 3) * (th + 24 + gap)
        w, h, body = read_tga(os.path.join(ROOT, "Media", "Talents", "bg_%s.tga" % key))
        canvas.blit(x, cy, w, h, body, scale=w // tw)
        canvas.text(x + 2, cy + th + 8, "BG_%s" % key.upper(), TEXT)
    y += 3 * (th + 24 + gap)
    canvas.text(gap + 4, y + 8, "PROCURANDO GRUPO (MEDIA/GROUPFINDER)", TITLE, 2)
    y += 30
    for key, name, _ in LFG:
        w, h, body = read_tga(os.path.join(ROOT, "Media", "GroupFinder", "cat_%s.tga" % key))
        canvas.blit(gap, y, w, h, body)
        canvas.text(gap + 2, y + h + 8, "CAT_%s" % key.upper(), TEXT)
        y += h + 24 + gap
    canvas.save(os.path.join(ROOT, "assets", "backgrounds", "backgrounds.png"))

    sizes = {out: (w, h, opts) for _, out, w, h, *opts in art.ART}
    lines = [
        "# Fundos do ForeverUI",
        "",
        "As pinturas de fundo que o addon usa: [backgrounds.png](backgrounds.png), reduzidas. Este",
        "catálogo é só referência: o jogo não lê nada de `assets/`.",
        "",
        "- Os arquivos que o jogo carrega são os `.tga` (32 bits, lados em potência de 2) da tabela.",
        "- Eles vêm de PNGs gerados por IA (em `temp/arte/`, fora do git), convertidos por",
        "  `tools/import_art.py`. O importador corta faixas pretas, recorta na proporção mostrada no",
        "  jogo (nunca estica) e escurece os talentos (`dim` 0.7); os prompts ficam em `temp/prompts/art/`.",
        "- Para trocar um fundo: salve o PNG novo em `temp/arte/` com o mesmo nome, rode",
        "  `python -I tools/import_art.py temp arte/fundos/<arquivo>.png` e depois",
        "  `python -I tools/make_catalog.py`.",
        "",
        "Versão limpa para outros apps (PNG sem texto, no tamanho do jogo): [talents/](talents/README.md)",
        "e [groupfinder/](groupfinder/README.md), geradas por `python -I tools/export_assets.py temp`.",
        "",
        "## Talentos",
        "",
        "Um fundo por classe, com as 3 especializações lado a lado (esquerda, meio, direita), atrás das",
        "árvores da janela de talentos (`Blizzard/Talents.lua`, PaintClassArt). Pintado em 2:1 e",
        "esticado pelo jogo para ~1212 x 595; o addon põe uma sombra de 30% por cima.",
        "Prompt: `58-talent-backgrounds`.",
        "",
        "| Classe | Especializações (esq., meio, dir.) | Arquivo | Tamanho |",
        "|---|---|---|---|",
    ]
    for key, name, specs in CLASSES:
        out = "Media/Talents/bg_%s" % key
        lines.append("| %s | %s | `%s.tga` | %d x %d |" % (name, specs, out, sizes[out][0], sizes[out][1]))
    lines += [
        "",
        "## Procurando grupo",
        "",
        "Faixas dos botões de categoria (~490 x 66 na tela, 7,4:1), com o nome em dourado à esquerda",
        "(`Blizzard/GroupFinder.lua`, PaintCategory). Prompt: `61-groupfinder-categories`.",
        "",
        "| Categoria | categoryID | Arquivo | Tamanho |",
        "|---|---|---|---|",
    ]
    for key, name, cid in LFG:
        out = "Media/GroupFinder/cat_%s" % key
        lines.append("| %s | %d | `%s.tga` | %d x %d |" % (name, cid, out, sizes[out][0], sizes[out][1]))
    lines.append("")
    write_text(os.path.join(ROOT, "assets", "backgrounds", "README.md"), lines)
    print("assets/backgrounds: %d talent + %d group finder" % (len(CLASSES), len(LFG)))


def strip_accents(text):
    table = str.maketrans("áàâãéêíóôõúçÁÀÂÃÉÊÍÓÔÕÚÇ", "aaaaeeioooucAAAAEEIOOOUC")
    return text.translate(table)


def write_text(path, lines):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))


if __name__ == "__main__":
    build_icons()
    build_backgrounds()
