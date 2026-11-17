r"""Empacota os mockups (docs/interfaces) para publicar: cada página vira um HTML só, com
foui.css, foui.js e as imagens embutidos (data:). As fontes do jogo NÃO entram (ficam só locais).

  python -I tools/html/bundle.py <pasta de saída>

Grava <saída>/index.html e <saída>/<página>.html e imprime o tamanho de cada um.
"""
import base64
import mimetypes
import os
import re
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "docs", "interfaces")
FONT_FACE = re.compile(r"@font-face\s*\{[^}]*\}\s*")


def data_uri(path):
    mime = mimetypes.guess_type(path)[0] or "application/octet-stream"
    with open(path, "rb") as f:
        return "data:%s;base64,%s" % (mime, base64.b64encode(f.read()).decode("ascii"))


BIG = 64 * 1024  # larger images stay files beside the pages (once), not repeated data: in each page
copied = set()  # img/... paths copied to the output


def inline_urls(text, base, out=None):
    """src="img/..." and url(img/...) -> data URIs (relative to base); big ones copied to out."""
    missing = set()

    def resolve(ref):
        if ref.startswith(("data:", "http:", "https:", "#")) or not ref:
            return None
        path = os.path.normpath(os.path.join(base, ref))
        if not os.path.isfile(path):
            missing.add(ref)
            return None
        if out and os.path.getsize(path) > BIG:
            rel = os.path.relpath(path, SRC).replace(os.sep, "/")
            dst = os.path.join(out, rel)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copyfile(path, dst)
            copied.add(rel)
            return rel
        return data_uri(path)

    def attr(m):
        uri = resolve(m.group(2))
        return m.group(1) + (uri or m.group(2)) + m.group(3)

    def css(m):
        uri = resolve(m.group(2))
        return "url(" + m.group(1) + (uri or m.group(2)) + m.group(1) + ")"

    text = re.sub(r'(\bsrc=")([^"]+\.(?:png|jpg|jpeg|gif|svg|webp))(")', attr, text)
    text = re.sub(r"""url\((["']?)([^"')]+\.(?:png|jpg|jpeg|gif|svg|webp))\1\)""", css, text)
    return text, missing


def main(out):
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(SRC, "assets", "foui.css"), encoding="utf-8") as f:
        css = FONT_FACE.sub("", f.read())
    css, missing_css = inline_urls(css, os.path.join(SRC, "assets"))
    with open(os.path.join(SRC, "assets", "foui.js"), encoding="utf-8") as f:
        js = f.read()
    total = 0
    for name in sorted(os.listdir(SRC)):
        if not name.endswith(".html"):
            continue
        with open(os.path.join(SRC, name), encoding="utf-8") as f:
            html = f.read()
        html = html.replace('<link rel="stylesheet" href="assets/foui.css">', "<style>\n" + css + "\n</style>")
        html = html.replace('<script src="assets/foui.js"></script>', "<script>\n" + js + "\n</script>")
        html = FONT_FACE.sub("", html)
        html, missing = inline_urls(html, SRC, out)
        if name == "index.html":
            # the published main page gets its own document skeleton: only the content goes
            html = re.sub(r"(?i)<!doctype html>|</?html[^>]*>|</?head>|</?body>|<meta charset[^>]*>|<meta name=\"viewport\"[^>]*>", "", html).strip()
        with open(os.path.join(out, name), "w", encoding="utf-8") as f:
            f.write(html)
        size = os.path.getsize(os.path.join(out, name))
        total += size
        print("%-28s %7.0f KB%s" % (name, size / 1024, ("  FALTAM: " + ", ".join(sorted(missing))) if missing else ""))
    if missing_css:
        print("foui.css: faltam", ", ".join(sorted(missing_css)))
    for rel in sorted(copied):
        size = os.path.getsize(os.path.join(out, rel))
        total += size
        print("%-28s %7.0f KB  (arquivo à parte)" % (rel, size / 1024))
    print("total %.1f MB" % (total / 1048576))


if __name__ == "__main__":
    main(sys.argv[1])
