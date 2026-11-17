r"""Textos em português das strings do addon, para os mockups (docs/interfaces).

  python -I tools/html/l10n.py KEY [KEY ...]           o texto ptBR de cada chave (a última definição)
  python -I tools/html/l10n.py --file Hub/Locale.lua   todas as chaves com o texto ptBR desse arquivo
  python -I tools/html/l10n.py --grep palavra          chaves cujo texto (en ou pt) contém a palavra

Lê as tabelas de Locale.lua e os F.AddStrings({en}, {pt}) dos módulos: a segunda definição de uma
chave no mesmo arquivo é a portuguesa.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PAT = re.compile(r'^\s*\[?"?([A-Z][A-Z0-9_]+)"?\]?\s*=\s*("(?:[^"\\]|\\.)*"|\[\[.*?\]\])\s*,?\s*(--.*)?$')
SKIP = ("temp", ".git", "tools", os.path.join("Map", "Data"))


def scan():
    table = {}  # key -> list of (file, line, value)
    for dirpath, dirs, files in os.walk(ROOT):
        rel = os.path.relpath(dirpath, ROOT)
        if rel.startswith(SKIP):
            dirs[:] = []
            continue
        for name in files:
            if not name.endswith(".lua"):
                continue
            path = os.path.join(dirpath, name)
            with open(path, encoding="utf-8", errors="replace") as f:
                for i, line in enumerate(f, 1):
                    m = PAT.match(line)
                    if m:
                        value = m.group(2)
                        value = value[1:-1] if value.startswith('"') else value[2:-2]
                        value = value.replace(r'\"', '"')
                        table.setdefault(m.group(1), []).append((os.path.relpath(path, ROOT), i, value))
    return table


def main(args):
    table = scan()
    if not args:
        print(__doc__)
    elif args[0] == "--file":
        target = os.path.normpath(args[1])
        for key, entries in sorted(table.items()):
            mine = [e for e in entries if os.path.normpath(e[0]) == target]
            if mine:
                print("%s = %s" % (key, mine[-1][2]))
    elif args[0] == "--grep":
        word = args[1].lower()
        for key, entries in sorted(table.items()):
            if any(word in e[2].lower() for e in entries):
                print("%s = %s   (%s)" % (key, entries[-1][2], entries[-1][0]))
    else:
        for key in args:
            entries = table.get(key)
            print("%s = %s" % (key, entries[-1][2] if entries else "(não achei)"))


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    main(sys.argv[1:])
