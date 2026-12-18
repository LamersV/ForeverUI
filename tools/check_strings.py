"""Checks ForeverUI's string tables against the code that reads them. Plain Python.

    python -I tools/check_strings.py            errors and warnings, counts of the rest
    python -I tools/check_strings.py --all      also every unused key and dynamic read
    python -I tools/check_strings.py --json F   also writes what it found to the file F

Where strings are defined:
  - F.L: the tables of Core/Locale.lua (English `local L`, Portuguese `local pt`) and every
    F.AddStrings(english, portuguese) call;
  - a part's own table: a file that ends with `ns.L = L` after its own `local L = {...}` (and
    `local pt = {...}`), read by that part's files as ns.L (or F.<Part>.L from elsewhere). A part
    without such a file has ns.L = F.L.

Errors (exit 1):
  - a key defined twice: in two places of F.L (the game raises "string X defined twice" and the
    second text replaces the first), or twice in the same table;
  - a key read and not defined: L.X, ns.L.X, F.L.X, F.<Part>.L.X, L["X"], resolved to the table
    the file's L points at. Reads with a computed key (L[name], L["PREFIX_" .. x]) are listed
    apart (--all); a literal prefix or suffix in them marks the matching keys as maybe used.

Warnings: a key in English without Portuguese, or in Portuguese without English (that one is
lost: F.AddStrings and the part tables only keep the English keys' translations... the part
tables keep it, but an English client gets nil).

Information: keys never read (no L.X and the name never appears in the code, not even as a
string for a computed read), with a count per table.
"""

import collections
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKIP = {"temp", "tools", ".git", ".claude", "docs"}
PARTS = ("Hub", "Map", "Groups")


# --- a small Lua lexer: names, strings, numbers and symbols, with lines; comments dropped ---

TOKEN = re.compile(r"""
    (?P<space>[ \t\r\n]+)
  | (?P<name>[A-Za-z_][A-Za-z0-9_]*)
  | (?P<number>0[xX][0-9a-fA-F.]+(?:[pP][+-]?\d+)?|\d+\.?\d*(?:[eE][+-]?\d+)?|\.\d+(?:[eE][+-]?\d+)?)
  | (?P<op>\.\.\.|\.\.|==|~=|<=|>=|::|//|<<|>>|[-+*/%^#&~|<>=(){}\[\];:,.])
""", re.X)
LONG_OPEN = re.compile(r"\[(=*)\[")
ESCAPES = {"n": "\n", "t": "\t", "r": "\r", "a": "\a", "b": "\b", "f": "\f", "v": "\v",
           "\\": "\\", '"': '"', "'": "'", "\n": "\n"}


class Token:
    __slots__ = ("kind", "value", "line", "start", "end")

    def __init__(self, kind, value, line, start, end):
        self.kind, self.value, self.line, self.start, self.end = kind, value, line, start, end

    def __repr__(self):
        return "%s:%r@%d" % (self.kind, self.value, self.line)


def decode(body):
    out, i = [], 0
    while i < len(body):
        c = body[i]
        if c != "\\":
            out.append(c)
            i += 1
            continue
        n = body[i + 1] if i + 1 < len(body) else ""
        if n in ESCAPES:
            out.append(ESCAPES[n])
            i += 2
        elif n.isdigit():
            m = re.match(r"\d{1,3}", body[i + 1:])
            out.append(chr(int(m.group(0))))
            i += 1 + len(m.group(0))
        elif n == "x":
            out.append(chr(int(body[i + 2:i + 4], 16)))
            i += 4
        elif n == "z":
            i += 2
            while i < len(body) and body[i] in " \t\r\n":
                i += 1
        else:
            out.append(n)
            i += 2
    return "".join(out)


def lex(text):
    tokens, i, line, n = [], 0, 1, len(text)
    while i < n:
        c = text[i]
        if c == "-" and text.startswith("--", i):
            m = LONG_OPEN.match(text, i + 2)
            if m:
                close = "]" + m.group(1) + "]"
                j = text.find(close, m.end())
                j = n if j < 0 else j + len(close)
            else:
                j = text.find("\n", i)
                j = n if j < 0 else j
            line += text.count("\n", i, j)
            i = j
            continue
        if c == "[":
            m = LONG_OPEN.match(text, i)
            if m:
                close = "]" + m.group(1) + "]"
                j = text.find(close, m.end())
                j = n if j < 0 else j + len(close)
                body = text[m.end():j - len(close)]
                if body.startswith("\n"):
                    body = body[1:]
                tokens.append(Token("string", body, line, i, j))
                line += text.count("\n", i, j)
                i = j
                continue
        if c in "\"'":
            j = i + 1
            while j < n and text[j] != c:
                if text[j] == "\\":
                    j += 1
                elif text[j] == "\n":
                    break
                j += 1
            tokens.append(Token("string", decode(text[i + 1:j]), line, i, j + 1))
            line += text.count("\n", i, j + 1)
            i = j + 1
            continue
        m = TOKEN.match(text, i)
        if not m:
            i += 1
            continue
        kind = m.lastgroup
        if kind == "space":
            line += m.group(0).count("\n")
        else:
            tokens.append(Token(kind, m.group(0), line, i, m.end()))
        i = m.end()
    return tokens


def is_op(tok, value):
    return tok is not None and tok.kind == "op" and tok.value == value


def is_name(tok, value=None):
    return tok is not None and tok.kind == "name" and (value is None or tok.value == value)


def at(tokens, i):
    return tokens[i] if 0 <= i < len(tokens) else None


def match_close(tokens, i):
    """Index of the token closing the bracket at i."""
    pairs = {"{": "}", "(": ")", "[": "]"}
    want, depth = [], 0
    for j in range(i, len(tokens)):
        t = tokens[j]
        if t.kind != "op":
            continue
        if t.value in pairs:
            want.append(pairs[t.value])
        elif want and t.value == want[-1]:
            want.pop()
            if not want:
                return j
    return len(tokens) - 1


class Entry:
    __slots__ = ("key", "line", "value", "source", "start", "end")

    def __init__(self, key, line, value, source, start=0, end=0):
        self.key, self.line, self.value, self.source = key, line, value, source
        self.start, self.end = start, end  # the entry's text: key to the end of the value


def table_entries(tokens, text, i):
    """Top-level `key = value` entries of the table constructor opening at token i."""
    end = match_close(tokens, i)
    entries, j = [], i + 1
    while j < end:
        t, nxt = tokens[j], at(tokens, j + 1)
        key, vstart = None, None
        if is_name(t) and is_op(nxt, "="):
            key, vstart = t.value, j + 2
        elif is_op(t, "[") and at(tokens, j + 1) and tokens[j + 1].kind == "string" \
                and is_op(at(tokens, j + 2), "]") and is_op(at(tokens, j + 3), "="):
            key, vstart = tokens[j + 1].value, j + 4
        # the value runs to the next , or ; at this level
        k = vstart if vstart is not None else j
        while k < end:
            tk = tokens[k]
            if tk.kind == "op" and tk.value in "{([":
                k = match_close(tokens, k) + 1
                continue
            if tk.kind == "op" and tk.value in ",;":
                break
            k += 1
        if key is not None:
            parts = tokens[vstart:k]
            value = None
            if parts and all(p.kind == "string" or is_op(p, "..") for p in parts) \
                    and parts[0].kind == "string" and len(parts) % 2 == 1:
                value = "".join(p.value for p in parts if p.kind == "string")
            source = text[tokens[vstart].start:tokens[k - 1].end] if k > vstart else ""
            entries.append(Entry(key, t.line, value, source, t.start, tokens[k - 1].end))
        j = k + 1
    return entries, end


class Table:
    """One table of strings: English or Portuguese, of F.L or of a part."""

    def __init__(self, space, lang, rel, line, entries, span=(0, 0)):
        self.space, self.lang, self.rel, self.line, self.entries = space, lang, rel, line, entries
        self.span = span  # (start, end) of the table constructor in the file's text
        self.pair = None


def part_of(rel):
    top = rel.split("/", 1)[0]
    return top if top in PARTS else None


def find_tables(rel, tokens, text, part_files):
    """The string tables a file defines: [(english, portuguese or None)]."""
    found = []
    own = rel in part_files
    for i, t in enumerate(tokens):
        # F.AddStrings({...}, {...})
        if is_name(t, "AddStrings") and is_op(at(tokens, i - 1), ".") and is_name(at(tokens, i - 2), "F") \
                and is_op(at(tokens, i + 1), "(") and is_op(at(tokens, i + 2), "{"):
            en_entries, end = table_entries(tokens, text, i + 2)
            en = Table("F", "en", rel, t.line, en_entries, (tokens[i + 2].start, tokens[end].end))
            pt = None
            if is_op(at(tokens, end + 1), ",") and is_op(at(tokens, end + 2), "{"):
                pt_entries, pt_end = table_entries(tokens, text, end + 2)
                pt = Table("F", "pt", rel, tokens[end + 2].line, pt_entries,
                           (tokens[end + 2].start, tokens[pt_end].end))
            found.append((en, pt))
        # local L = {...} / local pt = {...} in Core/Locale.lua and in a part's own table file
        elif (rel == "Core/Locale.lua" or own) and is_name(t, "local") and is_op(at(tokens, i + 2), "=") \
                and is_op(at(tokens, i + 3), "{") and is_name(at(tokens, i + 1)) \
                and tokens[i + 1].value in ("L", "pt"):
            space = "F" if rel == "Core/Locale.lua" else part_of(rel)
            lang = "en" if tokens[i + 1].value == "L" else "pt"
            entries, end = table_entries(tokens, text, i + 3)
            table = Table(space, lang, rel, t.line, entries, (tokens[i + 3].start, tokens[end].end))
            if lang == "en":
                found.append((table, None))
            else:
                for k, (en, pt) in enumerate(found):
                    if en.rel == rel and en.space == space and pt is None:
                        found[k] = (en, table)
                        break
                else:
                    found.append((Table(space, "en", rel, t.line, []), table))
    for en, pt in found:
        en.pair = pt
        if pt:
            pt.pair = en
    return found


# `[local] a, L, b = x, F.L, y`: what a name points at from there on (to the next such line)
ASSIGN = re.compile(r"(?<![.\w])(?:local\s+)?([A-Za-z_]\w*(?:\s*,\s*[A-Za-z_]\w*)*)\s*=(?!=)\s*([^\n]*)")
SOURCE = re.compile(r"^(?:\w+\s+or\s+)?(F\.L|ns\.L|F\.(\w+)\.L)\b(?!\s*[.\[:(])")


def bindings(text):
    """name -> [(position, target)]: target "F.L", "ns.L", "F.<Part>.L" or None (something else).
    Only the names bound to a string table somewhere in the file are kept."""
    found = collections.defaultdict(list)
    for m in ASSIGN.finditer(text):
        names = [n.strip() for n in m.group(1).split(",")]
        values = [v.strip() for v in m.group(2).split("--")[0].split(",")]
        for index, name in enumerate(names):
            value = values[index] if index < len(values) else ""
            source = SOURCE.match(value)
            found[name].append((m.start(), source and source.group(1)))
    return {name: bound for name, bound in found.items() if any(v for _, v in bound)}


def toc_order():
    order = []
    with open(os.path.join(ROOT, "!ForeverUI.toc"), encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if line and not line.startswith("#"):
                order.append(line.replace("\\", "/"))
    return order


def in_function(tokens):
    """For each token: inside a function body (runs later, not while the file loads)."""
    marks, stack = [], []
    for t in tokens:
        if t.kind == "name":
            if t.value == "function":
                stack.append(True)
            elif t.value in ("if", "do", "repeat"):  # (while/for open with their do)
                stack.append(False)
            elif t.value in ("end", "until") and stack:
                stack.pop()
        marks.append(any(stack))
    return marks


def load_order(lexed, tables, read_at, defined):
    """Reads made while the files load (outside any function), in TOC order, of a key whose
    table has not run yet: nil in the game."""
    by_file = collections.defaultdict(list)
    for table in tables:
        if table.lang == "en":
            by_file[table.rel].append((table.span[0], 0, table))
    for space, key, rel, line, pos in read_at:
        if key in defined.get(space, {}):
            by_file[rel].append((pos, 1, (space, key, line)))
    now, early = collections.defaultdict(set), []
    for rel in toc_order():
        if rel not in lexed:
            continue
        tokens = lexed[rel]
        marks = dict(zip((t.start for t in tokens), in_function(tokens)))
        for pos, kind, item in sorted(by_file[rel], key=lambda e: (e[0], e[1])):
            if kind == 0:
                now[item.space].update(e.key for e in item.entries)
            elif not marks.get(pos) and item[1] not in now[item[0]]:
                early.append((item[0], item[1], rel, item[2]))
    return early


def read_files():
    files = {}
    for root, dirs, names in os.walk(ROOT):
        dirs[:] = sorted(d for d in dirs if d not in SKIP)
        for name in sorted(names):
            if name.endswith(".lua"):
                path = os.path.join(root, name)
                rel = os.path.relpath(path, ROOT).replace("\\", "/")
                with open(path, encoding="utf-8", errors="replace") as f:
                    files[rel] = f.read()
    return files


def analyse(files):
    lexed = {rel: lex(text) for rel, text in files.items()}

    # parts with a table of their own: `ns.L = L` (a local table), not `ns.L = F.L`
    part_files = {}
    for rel, tokens in lexed.items():
        part = part_of(rel)
        if not part:
            continue
        for i, t in enumerate(tokens):
            if is_name(t, "ns") and is_op(at(tokens, i + 1), ".") and is_name(at(tokens, i + 2), "L") \
                    and is_op(at(tokens, i + 3), "=") and is_name(at(tokens, i + 4), "L"):
                part_files[rel] = part
    own_parts = set(part_files.values())

    def space_of_part(part):
        return part if part in own_parts else "F"

    tables = []
    for rel in sorted(files):
        for en, pt in find_tables(rel, lexed[rel], files[rel], part_files):
            tables.append(en)
            if pt:
                tables.append(pt)

    defined = collections.defaultdict(lambda: collections.defaultdict(list))  # space -> key -> [table]
    twice = []
    for table in tables:
        seen = collections.Counter(e.key for e in table.entries)
        for key, count in seen.items():
            if count > 1:
                twice.append("%s: %d times in the %s table of %s (line %d)" % (
                    key, count, table.lang, table.rel, table.line))
        if table.lang == "en":
            for key in seen:
                defined[table.space][key].append(table)
    for space, keys in defined.items():
        for key, where in keys.items():
            if len(where) > 1:
                twice.append("%s: %s" % (key, ", ".join("%s:%d" % (w.rel, w.line) for w in where)))

    # definition spans (the code outside them is where a key can be read)
    spans = collections.defaultdict(list)
    for table in tables:
        spans[table.rel].append(table.span)

    def inside(rel, pos):
        return any(a <= pos < b for a, b in spans[rel])

    # reads
    reads = []  # (space, key, rel, line)
    read_at = []  # (space, key, rel, line, position in the text)
    dynamic = []  # (space, rel, line, expression)
    unbound = []
    # names and strings outside the tables, and literal prefixes/suffixes of computed reads, per
    # table: a file's mentions count for the tables it reads (a key named in a file that never
    # touches the Hub's table does not keep a Hub key alive)
    mentioned = collections.defaultdict(set)
    prefixes, suffixes = collections.defaultdict(set), collections.defaultdict(set)
    for rel, tokens in lexed.items():
        text = files[rel]
        part = part_of(rel)
        bound = bindings(text)
        names = set(bound) | {"L"}

        def binding_at(name, pos):
            # the last binding before pos; with none before it, the file's first one (a file that
            # declares L at the top and assigns it in a function at the bottom)
            bound_name = bound.get(name, [])
            before = [value for start, value in bound_name if start <= pos]
            target = before[-1] if before else next((v for _, v in bound_name if v), None)
            if target is None:
                return None
            if target == "F.L":
                return "F"
            if target == "ns.L":
                return space_of_part(part) if part else "F"
            name = target.split(".")[1]
            return space_of_part(name) if name in PARTS else "F"

        defines = rel == "Core/Locale.lua" or rel in part_files
        here, here_prefixes, touched = set(), set(), set()
        for name, bound_name in bound.items():
            touched.update(binding_at(name, start) for start, value in bound_name if value)
        for i, t in enumerate(tokens):
            # (a name after a dot is a field: L.X is a read, counted below, and t.X is not a key)
            if (t.kind == "string" or (t.kind == "name" and not is_op(at(tokens, i - 1), "."))) \
                    and not inside(rel, t.start):
                here.add(t.value)
                if t.kind == "string" and re.fullmatch(r"[A-Z][A-Z0-9_]*_", t.value):
                    here_prefixes.add(t.value)
            if t.kind != "name" or t.value not in names or inside(rel, t.start):
                continue
            prev, prev2, prev3 = at(tokens, i - 1), at(tokens, i - 2), at(tokens, i - 3)
            if is_op(prev, "."):
                if t.value != "L":
                    continue
                if is_name(prev2, "F"):
                    space = "F"
                elif is_name(prev2, "ns"):
                    space = space_of_part(part) if part else "F"
                elif prev2 and prev2.kind == "name" and prev2.value in PARTS and is_op(prev3, ".") \
                        and is_name(at(tokens, i - 4), "F"):
                    space = space_of_part(prev2.value)
                else:
                    continue  # some other table's field L
            elif defines:
                continue  # the definition files' own loops
            else:
                space = binding_at(t.value, t.start)
            nxt = at(tokens, i + 1)
            key = None
            if is_op(nxt, ".") and is_name(at(tokens, i + 2)):
                key = tokens[i + 2].value
            elif is_op(nxt, "[") and at(tokens, i + 2) and tokens[i + 2].kind == "string" \
                    and is_op(at(tokens, i + 3), "]"):
                key = tokens[i + 2].value
            elif is_op(nxt, "["):
                close = match_close(tokens, i + 1)
                expr = text[tokens[i + 2].start:tokens[close - 1].end] if close > i + 2 else ""
                inner = tokens[i + 2:close]
                if inner and inner[0].kind == "string" and is_op(at(tokens, i + 3), ".."):
                    prefixes[space].add(inner[0].value)
                if len(inner) >= 2 and inner[-1].kind == "string" and is_op(inner[-2], ".."):
                    suffixes[space].add(inner[-1].value)
                touched.add(space)
                if space is None:
                    unbound.append((rel, t.line, t.value + "[" + expr + "]"))
                else:
                    dynamic.append((space, rel, t.line, expr))
                continue
            else:
                continue
            if space is None:
                unbound.append((rel, t.line, t.value + "." + key))
                continue
            reads.append((space, key, rel, t.line))
            read_at.append((space, key, rel, t.line, t.start))
            touched.add(space)
        for space in touched:
            if space:
                mentioned[space] |= here
                prefixes[space] |= here_prefixes

    undefined = [(s, k, r, l) for s, k, r, l in reads if k not in defined.get(s, {})]
    early = load_order(lexed, tables, read_at, defined)
    read_keys = {(s, k) for s, k, _, _ in reads}

    unused = collections.defaultdict(list)  # space -> [(key, table)]
    maybe = collections.defaultdict(list)
    for space, keys in defined.items():
        for key, where in keys.items():
            if (space, key) in read_keys or key in mentioned[space]:
                continue
            stem_used = any(key.endswith(sfx) and key[:-len(sfx)] in mentioned[space] for sfx in suffixes[space])
            if stem_used or any(key.startswith(p) for p in prefixes[space]):
                maybe[space].append((key, where[0]))
            else:
                unused[space].append((key, where[0]))

    no_pt, no_en = [], []
    for table in tables:
        if table.lang != "en":
            continue
        en_keys = {e.key for e in table.entries}
        pt_keys = {e.key for e in table.pair.entries} if table.pair else set()
        for key in sorted(en_keys - pt_keys):
            no_pt.append((key, table.rel))
        for key in sorted(pt_keys - en_keys):
            no_en.append((key, table.rel))

    return {
        "tables": tables, "defined": defined, "twice": twice, "undefined": undefined, "early": early,
        "dynamic": dynamic, "unbound": unbound, "unused": unused, "maybe": maybe,
        "no_pt": no_pt, "no_en": no_en, "own_parts": sorted(own_parts), "reads": reads,
    }


def main(argv):
    show_all = "--all" in argv
    out = argv[argv.index("--json") + 1] if "--json" in argv else None
    r = analyse(read_files())

    def section(title, lines, limit=None):
        print("\n== %s (%d)" % (title, len(lines)))
        for line in lines[:limit] if limit is not None else lines:
            print("  " + line)
        if limit is not None and len(lines) > limit:
            print("  ... %d more (--all)" % (len(lines) - limit))

    print("tables: F.L%s" % "".join(", %s.L" % p for p in r["own_parts"]))
    for space in sorted(r["defined"]):
        n_tables = sum(1 for t in r["tables"] if t.space == space and t.lang == "en")
        print("  %s: %d keys in %d English tables" % (space, len(r["defined"][space]), n_tables))

    section("ERROR defined twice", sorted(r["twice"]))
    section("ERROR read and not defined",
            ["%s.L.%s  %s:%d" % (s, k, rel, line) for s, k, rel, line in sorted(r["undefined"])])
    section("ERROR read while the files load, before the file that defines it (TOC order)",
            ["%s.L.%s  %s:%d" % e for e in r["early"]])
    section("ERROR L read in a file whose L is not a string table",
            ["%s:%d  %s" % u for u in sorted(r["unbound"])])
    section("warning: English without Portuguese",
            ["%s  (%s)" % (k, rel) for k, rel in r["no_pt"]], None if show_all else 20)
    section("warning: Portuguese without English (an English client reads nil)",
            ["%s  (%s)" % (k, rel) for k, rel in r["no_en"]])
    dyn = ["%s.L[%s]  %s:%d" % (s, e, rel, line) for s, rel, line, e in sorted(r["dynamic"])]
    section("info: computed reads", dyn, None if show_all else 0)
    for space in sorted(r["defined"]):
        unused = sorted("%s  (%s)" % (k, t.rel) for k, t in r["unused"][space])
        maybe = sorted("%s  (%s)" % (k, t.rel) for k, t in r["maybe"][space])
        section("info: %s keys never read" % space, unused, None if show_all else 0)
        section("info: %s keys only matching a computed read" % space, maybe, None if show_all else 0)

    total = sum(len(k) for k in r["defined"].values())
    print("\n%d keys, %d defined twice, %d read and not defined" % (
        total, len(r["twice"]), len(r["undefined"]) + len(r["unbound"])))

    if out:
        data = {
            "defined": {s: {k: [t.rel for t in w] for k, w in keys.items()} for s, keys in r["defined"].items()},
            "twice": r["twice"],
            "undefined": r["undefined"],
            "unbound": r["unbound"],
            "dynamic": r["dynamic"],
            "unused": {s: [k for k, _ in v] for s, v in r["unused"].items()},
            "maybe": {s: [k for k, _ in v] for s, v in r["maybe"].items()},
            "no_pt": r["no_pt"], "no_en": r["no_en"],
            "reads": r["reads"],
        }
        with open(out, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=1)

    return 1 if r["twice"] or r["undefined"] or r["unbound"] or r["early"] else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
