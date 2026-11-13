"""Tiny parser for Lua table literals (data files): strings, numbers, booleans, nil, tables."""

import re

TOKEN = re.compile(r"""
    (?P<ws>\s+|--\[(?P<eq>=*)\[.*?\](?P=eq)\]|--[^\n]*)
  | (?P<num>-?0x[0-9a-fA-F]+|-?\d+\.?\d*(?:[eE][-+]?\d+)?|-?\.\d+)
  | (?P<str>"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\[(?P<seq>=*)\[.*?\](?P=seq)\])
  | (?P<name>[A-Za-z_][A-Za-z0-9_]*)
  | (?P<op>[{}\[\]=,;()])
""", re.S | re.X)


def unquote(s):
    if s.startswith("["):
        return s[s.index("[", 1) + 1:s.rindex("]", 0, -1)]
    body = s[1:-1]
    return re.sub(r"\\(.)", lambda m: {"n": "\n", "t": "\t"}.get(m.group(1), m.group(1)), body)


class Parser:
    def __init__(self, text, pos=0):
        self.text, self.pos = text, pos

    def tok(self, peek=False):
        pos = self.pos
        while True:
            m = TOKEN.match(self.text, pos)
            if not m:
                raise ValueError("bad token at %d: %r" % (pos, self.text[pos:pos + 40]))
            pos = m.end()
            if m.group("ws") is None:
                break
        if not peek:
            self.pos = pos
        kind = m.lastgroup if m.lastgroup not in ("eq", "seq") else "str"
        for k in ("num", "str", "name", "op"):
            if m.group(k) is not None:
                return k, m.group(k)
        raise ValueError

    def value(self):
        kind, t = self.tok()
        if kind == "num":
            return int(t, 16) if "x" in t.lower() else (float(t) if re.search(r"[.eE]", t) else int(t))
        if kind == "str":
            return unquote(t)
        if kind == "name":
            return {"true": True, "false": False, "nil": None}.get(t, ("ref", t))
        if t == "{":
            return self.table()
        raise ValueError("unexpected %r at %d" % (t, self.pos))

    def table(self):
        arr, d = [], {}
        while True:
            kind, t = self.tok(peek=True)
            if t == "}":
                self.tok()
                break
            if t == "[":
                self.tok()
                key = self.value()
                assert self.tok()[1] == "]"
                assert self.tok()[1] == "="
                d[key] = self.value()
            elif kind == "name":
                save = self.pos
                self.tok()
                if self.tok(peek=True)[1] == "=":
                    self.tok()
                    d[t] = self.value()
                else:
                    self.pos = save
                    arr.append(self.value())
            else:
                arr.append(self.value())
            sep = self.tok(peek=True)[1]
            if sep in (",", ";"):
                self.tok()
        if not d:
            return arr
        for i, v in enumerate(arr):
            d[i + 1] = v
        return d


def table_at(text, pos):
    """Parses the table constructor that starts at the first '{' at or after pos."""
    p = Parser(text, text.index("{", pos))
    v = p.value()
    return v, p.pos
