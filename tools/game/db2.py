"""Minimal WDC5 DB2 reader (read-only, generic: no column names).

rows(data) -> list of (row_id, [field values]); a field is an int, or a list of ints for array
fields. Strings are int offsets: use read_string(). Handles the layouts the atlas / trait tables use.
"""
import struct


class Db2:
    def __init__(self, data):
        self.data = data
        if data[:4] != b"WDC5":
            raise ValueError("not WDC5: %r" % data[:4])
        (rec_count, field_count, rec_size, str_size, table_hash, layout_hash, min_id, max_id, locale,
         flags, id_index, total_fields, bp_off, lookup_cols, fsi_size, common_size, pallet_size,
         section_count) = struct.unpack_from("<IIIIIIIIIHHIIIIIII", data, 136)
        self.flags, self.id_index, self.field_count = flags, id_index, field_count
        p = 136 + struct.calcsize("<IIIIIIIIIHHIIIIIII")
        secs = []
        for _ in range(section_count):
            secs.append(struct.unpack_from("<QIIIIIIII", data, p))
            p += 40
        self.fields = [struct.unpack_from("<hH", data, p + 4 * i) for i in range(field_count)]
        p += 4 * field_count
        self.info = [struct.unpack_from("<HHIIIII", data, p + 24 * i)[:7] for i in range(field_count)]
        # (offset_bits, size_bits, additional, storage, a, b, c)
        p += fsi_size
        pallets, commons = [], []
        pallet_pos = p
        p += pallet_size
        common_pos = p
        p += common_size
        for i, inf in enumerate(self.info):
            st, add = inf[3], inf[2]
            if st in (3, 4):
                pallets.append(list(struct.unpack_from("<%dI" % (add // 4), data, pallet_pos)))
                pallet_pos += add
                commons.append(None)
            elif st == 2:
                d = {}
                for k in range(add // 8):
                    d[struct.unpack_from("<I", data, common_pos + 8 * k)[0]] = struct.unpack_from("<I", data, common_pos + 8 * k + 4)[0]
                common_pos += add
                commons.append(d)
                pallets.append(None)
            else:
                pallets.append(None)
                commons.append(None)
        self.pallets, self.commons = pallets, commons
        self.rows = []
        self.rec_size, self.rcount = rec_size, rec_count
        self.strings = bytearray()
        for (key, foff, rcount, ssize, orend, idsize, relsize, omcount, copycount) in secs:
            rec_start = foff
            strs_start = foff + rcount * rec_size
            str_base = len(self.strings)
            self.strings += data[strs_start:strs_start + ssize]
            q = strs_start + ssize
            ids = list(struct.unpack_from("<%dI" % (idsize // 4), data, q)) if idsize else []
            q += idsize
            copies = [struct.unpack_from("<II", data, q + 8 * k) for k in range(copycount)]
            if flags & 1:
                raise NotImplementedError("offset-map table")
            sec_rows = {}
            for r in range(rcount):
                rb = rec_start + r * rec_size
                rid = ids[r] if ids else None
                vals = self._record(rb, rid, strs_start, str_base)
                if rid is None:
                    rid = vals[id_index] if id_index < len(vals) else r
                sec_rows[rid] = vals
                self.rows.append((rid, vals))
            for new, old in copies:
                if old in sec_rows:
                    self.rows.append((new, sec_rows[old]))

    def _bits(self, rb, off, size):
        byte = rb + off // 8
        n = (off % 8 + size + 7) // 8
        v = int.from_bytes(self.data[byte:byte + n], "little") >> (off % 8)
        return v & ((1 << size) - 1)

    def _record(self, rb, rid, strs_start, str_base):
        out = []
        for i, (offb, sizeb, add, st, a, b, c) in enumerate(self.info):
            if st == 0:
                size = 32 - self.fields[i][0] if False else sizeb
                n = sizeb // 8 if sizeb % 8 == 0 and sizeb else 0
                if sizeb in (8, 16, 32, 64):
                    v = self._bits(rb, offb, sizeb)
                else:
                    v = self._bits(rb, offb, sizeb)
                out.append(v)
            elif st == 1:
                out.append(self._bits(rb, offb, sizeb))
            elif st == 5:
                v = self._bits(rb, offb, sizeb)
                if v >> (sizeb - 1):
                    v -= 1 << sizeb
                out.append(v)
            elif st == 2:
                out.append(self.commons[i].get(rid, a))
            elif st == 3:
                idx = self._bits(rb, offb, sizeb)
                out.append(self.pallets[i][idx])
            elif st == 4:
                idx = self._bits(rb, offb, sizeb)
                out.append(self.pallets[i][idx * c:(idx + 1) * c])
        return out

    def str_at(self, ridx, field, value):
        """String of a string-typed field: ridx = the record's index in the file (single section)."""
        base = ridx * self.rec_size + self.info[field][0] // 8 - self.rcount * self.rec_size
        return self.string(value + base)

    def string(self, off, rb_unused=None):
        s = self.strings
        e = s.find(b"\0", off)
        return s[off:e].decode("utf-8", "replace")
