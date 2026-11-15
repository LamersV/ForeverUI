import struct
def loads(b):
    v, i = _item(b, 0)
    return v
def _len(b, i, info):
    if info < 24: return info, i
    if info == 24: return b[i], i + 1
    if info == 25: return struct.unpack_from(">H", b, i)[0], i + 2
    if info == 26: return struct.unpack_from(">I", b, i)[0], i + 4
    if info == 27: return struct.unpack_from(">Q", b, i)[0], i + 8
    if info == 31: return None, i
    raise ValueError("bad info %d" % info)
def _item(b, i):
    ib = b[i]; i += 1
    major, info = ib >> 5, ib & 31
    if major == 7:
        if info == 20: return False, i
        if info == 21: return True, i
        if info in (22, 23): return None, i
        if info == 25:
            h = struct.unpack_from(">H", b, i)[0]; i += 2
            return struct.unpack(">e", struct.pack(">H", h))[0], i
        if info == 26: return struct.unpack_from(">f", b, i)[0], i + 4
        if info == 27: return struct.unpack_from(">d", b, i)[0], i + 8
        if info == 31: return StopIteration, i
        return info, i
    n, i = _len(b, i, info)
    if major == 0: return n, i
    if major == 1: return -1 - n, i
    if major in (2, 3):
        if n is None:
            parts = []
            while b[i] != 0xff:
                p, i = _item(b, i); parts.append(p)
            i += 1
            return (b"" if major == 2 else "").join(parts), i
        s = b[i:i + n]; i += n
        return (s if major == 2 else s.decode("utf-8", "replace")), i
    if major == 4:
        out = []
        while n is None or len(out) < n:
            if n is None and b[i] == 0xff: i += 1; break
            v, i = _item(b, i); out.append(v)
        return out, i
    if major == 5:
        out = {}
        k = 0
        while n is None or k < n:
            if n is None and b[i] == 0xff: i += 1; break
            key, i = _item(b, i); v, i = _item(b, i); out[key] = v; k += 1
        return out, i
    if major == 6:
        return _item(b, i)
