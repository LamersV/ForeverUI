"""Minimal read-only CASC reader for a local World of Warcraft install.

Reads .build.info, the build config, the local indices, the encoding and root files,
and decodes BLTE. Nothing in the install is written.
"""

import glob
import os
import struct
import zlib


def jenkins_hashlittle2(data, pc=0, pb=0):
    """Bob Jenkins' lookup3 hashlittle2 -> (pc, pb)."""
    length = len(data)
    a = b = c = (0xDEADBEEF + length + pc) & 0xFFFFFFFF
    c = (c + pb) & 0xFFFFFFFF

    def rot(x, k):
        return ((x << k) | (x >> (32 - k))) & 0xFFFFFFFF

    def mix(a, b, c):
        a = (a - c) & 0xFFFFFFFF; a ^= rot(c, 4); c = (c + b) & 0xFFFFFFFF
        b = (b - a) & 0xFFFFFFFF; b ^= rot(a, 6); a = (a + c) & 0xFFFFFFFF
        c = (c - b) & 0xFFFFFFFF; c ^= rot(b, 8); b = (b + a) & 0xFFFFFFFF
        a = (a - c) & 0xFFFFFFFF; a ^= rot(c, 16); c = (c + b) & 0xFFFFFFFF
        b = (b - a) & 0xFFFFFFFF; b ^= rot(a, 19); a = (a + c) & 0xFFFFFFFF
        c = (c - b) & 0xFFFFFFFF; c ^= rot(b, 4); b = (b + a) & 0xFFFFFFFF
        return a, b, c

    def final(a, b, c):
        c ^= b; c = (c - rot(b, 14)) & 0xFFFFFFFF
        a ^= c; a = (a - rot(c, 11)) & 0xFFFFFFFF
        b ^= a; b = (b - rot(a, 25)) & 0xFFFFFFFF
        c ^= b; c = (c - rot(b, 16)) & 0xFFFFFFFF
        a ^= c; a = (a - rot(c, 4)) & 0xFFFFFFFF
        b ^= a; b = (b - rot(a, 14)) & 0xFFFFFFFF
        c ^= b; c = (c - rot(b, 24)) & 0xFFFFFFFF
        return a, b, c

    i = 0
    while length > 12:
        a = (a + struct.unpack_from("<I", data, i)[0]) & 0xFFFFFFFF
        b = (b + struct.unpack_from("<I", data, i + 4)[0]) & 0xFFFFFFFF
        c = (c + struct.unpack_from("<I", data, i + 8)[0]) & 0xFFFFFFFF
        a, b, c = mix(a, b, c)
        length -= 12
        i += 12
    if length == 0:
        return c, b
    tail = data[i:] + b"\0" * (12 - length)
    a = (a + struct.unpack_from("<I", tail, 0)[0]) & 0xFFFFFFFF
    b = (b + struct.unpack_from("<I", tail, 4)[0]) & 0xFFFFFFFF
    c = (c + struct.unpack_from("<I", tail, 8)[0]) & 0xFFFFFFFF
    a, b, c = final(a, b, c)
    return c, b


def name_hash(path):
    norm = path.replace("/", "\\").upper().encode("ascii")
    pc, pb = jenkins_hashlittle2(norm)
    return (pc << 32) | pb


def blte_decode(data):
    if data[:4] != b"BLTE":
        raise ValueError("not BLTE")
    header_size = struct.unpack_from(">I", data, 4)[0]
    if header_size == 0:
        return chunk_decode(data[8:])
    count = struct.unpack_from(">I", data, 8)[0] & 0x00FFFFFF
    pos = 12
    chunks = []
    for _ in range(count):
        comp, _decomp = struct.unpack_from(">II", data, pos)
        chunks.append(comp)
        pos += 24
    pos = header_size
    out = []
    for comp in chunks:
        out.append(chunk_decode(data[pos:pos + comp]))
        pos += comp
    return b"".join(out)


def chunk_decode(chunk):
    mode = chunk[:1]
    if mode == b"N":
        return chunk[1:]
    if mode == b"Z":
        return zlib.decompress(chunk[1:])
    if mode == b"F":
        return blte_decode(chunk[1:])
    if mode == b"E":
        raise ValueError("encrypted chunk")
    raise ValueError("unknown BLTE mode %r" % mode)


class Casc:
    def __init__(self, root_dir, product):
        self.root_dir = root_dir
        info = self._build_info(product)
        self.version = info["Version"]
        build_key = info["Build Key"]
        self.build = self._config(build_key)
        self.data_dir = os.path.join(root_dir, "Data", "data")
        self._read_indices()
        self._read_encoding()
        self._read_root()

    def _build_info(self, product):
        with open(os.path.join(self.root_dir, ".build.info"), encoding="utf-8") as f:
            lines = [line.rstrip("\n") for line in f if line.strip()]
        names = [h.split("!")[0] for h in lines[0].split("|")]
        for line in lines[1:]:
            row = dict(zip(names, line.split("|")))
            if row.get("Product") == product:
                return row
        raise ValueError("product not installed: " + product)

    def _config(self, key):
        path = os.path.join(self.root_dir, "Data", "config", key[0:2], key[2:4], key)
        config = {}
        with open(path, encoding="utf-8") as f:
            for line in f:
                if "=" in line and not line.startswith("#"):
                    k, v = line.split("=", 1)
                    config[k.strip()] = v.split()
        return config

    def _read_indices(self):
        latest = {}
        for path in glob.glob(os.path.join(self.data_dir, "*.idx")):
            name = os.path.basename(path)
            bucket, version = name[:2], int(name[2:10], 16)
            if bucket not in latest or version > latest[bucket][0]:
                latest[bucket] = (version, path)
        self.index = {}
        for _, path in latest.values():
            data = open(path, "rb").read()
            header_size = struct.unpack_from("<I", data, 0)[0]
            pos = (8 + header_size + 0x0F) & ~0x0F
            entries_size = struct.unpack_from("<I", data, pos)[0]
            pos += 8
            for i in range(entries_size // 18):
                e = pos + i * 18
                key = data[e:e + 9]
                hi = data[e + 9]
                lo = struct.unpack_from(">I", data, e + 10)[0]
                size = struct.unpack_from("<I", data, e + 14)[0]
                archive = (hi << 2) | (lo >> 30)
                offset = lo & 0x3FFFFFFF
                self.index.setdefault(key, (archive, offset, size))

    def read_ekey(self, ekey):
        loc = self.index.get(ekey[:9])
        if not loc:
            raise KeyError("ekey not local: " + ekey.hex())
        archive, offset, size = loc
        with open(os.path.join(self.data_dir, "data.%03d" % archive), "rb") as f:
            f.seek(offset)
            raw = f.read(size)
        return blte_decode(raw[30:])

    def _read_encoding(self):
        ekey = bytes.fromhex(self.build["encoding"][1])
        data = self.read_ekey(ekey)
        if data[:2] != b"EN":
            raise ValueError("bad encoding file")
        ckey_size, ekey_size = data[3], data[4]
        ckey_page_kb = struct.unpack_from(">H", data, 5)[0]
        ckey_pages = struct.unpack_from(">I", data, 9)[0]
        espec_size = struct.unpack_from(">I", data, 18)[0]
        pos = 22 + espec_size + ckey_pages * (ckey_size + 16)
        page_size = ckey_page_kb * 1024
        self.encoding = {}
        for p in range(ckey_pages):
            page = pos + p * page_size
            e = page
            end = page + page_size
            while e < end:
                count = data[e]
                if count == 0:
                    break
                ckey = data[e + 6:e + 6 + ckey_size]
                first = data[e + 6 + ckey_size:e + 6 + ckey_size + ekey_size]
                self.encoding[ckey] = first
                e += 6 + ckey_size + ekey_size * count

    def read_ckey(self, ckey):
        return self.read_ekey(self.encoding[ckey])

    def _read_root(self):
        data = self.read_ckey(bytes.fromhex(self.build["root"][0]))
        self.by_id = {}  # fileDataID -> [(locale, content, ckey)]
        self.by_hash = {}  # name hash -> fileDataID
        pos = 0
        new_blocks = False
        if data[:4] == b"TSFM":
            header_size, version = struct.unpack_from("<II", data, 4)
            if header_size == 0x18:  # 10.1.7+: magic, header size, version, total, named, pad
                new_blocks = version >= 2
                pos = header_size
            else:  # 8.2: magic, total, named
                pos = 12
        while pos < len(data):
            if new_blocks:
                count, locale, f1, f2 = struct.unpack_from("<IIII", data, pos)
                f3 = data[pos + 16]
                content = f1 | f2 | (f3 << 17)
                pos += 17
            else:
                count, content, locale = struct.unpack_from("<III", data, pos)
                pos += 12
            deltas = struct.unpack_from("<%di" % count, data, pos)
            pos += 4 * count
            ckeys = [data[pos + 16 * i:pos + 16 * i + 16] for i in range(count)]
            pos += 16 * count
            has_names = not (content & 0x10000000)
            hashes = None
            if has_names:
                hashes = struct.unpack_from("<%dQ" % count, data, pos)
                pos += 8 * count
            fid = -1
            for i in range(count):
                fid = fid + 1 + deltas[i]
                self.by_id.setdefault(fid, []).append((locale, content, ckeys[i]))
                if hashes:
                    self.by_hash.setdefault(hashes[i], fid)

    def is_local(self, ckey):
        ekey = self.encoding.get(ckey)
        return ekey is not None and ekey[:9] in self.index

    def file_by_id(self, fid, locale_bits=(0x4000, 0x2)):
        """The file's data, preferring ptBR, then enUS, then any version stored locally."""
        entries = [e for e in self.by_id.get(fid, ()) if self.is_local(e[2])]
        if not entries:
            return None
        for bit in locale_bits:
            for locale, _content, ckey in entries:
                if locale & bit:
                    return self.read_ckey(ckey)
        return self.read_ckey(entries[0][2])

    def id_by_name(self, path):
        return self.by_hash.get(name_hash(path))
