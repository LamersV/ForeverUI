"""Finds the string keys defined twice in F.L: the English tables of every F.AddStrings call and
the base table of Core/Locale.lua. In the game the second one raises "string X defined twice"
and overwrites the first (the other part then shows the wrong text). Plain Python.

    python -I tools/check_strings.py

Prints each key defined in more than one file; exits 1 when there is one.
"""

import collections
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKIP = {"temp", "tools", ".git", ".claude"}
ADD = re.compile(r"F\.AddStrings\(\{(.*?)\n\}, \{", re.S)
KEY = re.compile(r"^\s*([A-Z][A-Z0-9_]*)\s*=", re.M)


def main():
    keys = collections.defaultdict(set)
    for root, dirs, files in os.walk(ROOT):
        dirs[:] = [d for d in dirs if d not in SKIP]
        for name in files:
            if not name.endswith(".lua"):
                continue
            path = os.path.join(root, name)
            rel = os.path.relpath(path, ROOT).replace("\\", "/")
            with open(path, encoding="utf-8", errors="replace") as f:
                text = f.read()
            if rel == "Core/Locale.lua":
                # (the English table: everything before the Portuguese one)
                text = text.split("local pt")[0]
                for key in KEY.findall(text):
                    keys[key].add(rel)
                continue
            for match in ADD.finditer(text):
                for key in KEY.findall(match.group(1)):
                    keys[key].add(rel)
    twice = {key: files for key, files in keys.items() if len(files) > 1}
    for key in sorted(twice):
        print("%s: %s" % (key, ", ".join(sorted(twice[key]))))
    print("%d keys, %d defined twice" % (len(keys), len(twice)))
    return 1 if twice else 0


if __name__ == "__main__":
    sys.exit(main())
