#!/usr/bin/env python3
"""Reads the game's DB/*.tbl tables.

  tbl.py <file.tbl>                       columns and row count
  tbl.py <file.tbl> <column=value>... [-c col,col] [-l en-US.bin] [-n max]

-l turns localizedTextId... columns into words.
"""
import struct, sys

INT, FLOAT, BOOL, LONG, TEXT = 3, 4, 11, 20, 130


class Table:
    def __init__(self, path):
        d = self.d = open(path, "rb").read()
        if d[:4] != b"LBTD":
            raise ValueError("not a .tbl")
        _nl, _u, self.size, nf, fo, self.count, _tot, ro, self.max_id, _lo = struct.unpack_from("<10Q", d, 8)
        self.rows_at = 0x60 + ro
        self.cols = []
        names = 0x60 + fo + nf * 24
        names += names % 16 and 16 - names % 16
        at = 0
        for i in range(nf):
            ln, _x, off, kind = struct.unpack_from("<IIQH", d, 0x60 + fo + i * 24)
            name = d[names + off:names + off + (ln - 1) * 2].decode("utf-16le")
            if kind in (LONG, TEXT) and at % 8:
                at += 4
            self.cols.append((name, kind, at))
            at += 8 if kind in (LONG, TEXT) else 4
        self.used = at

    def __iter__(self):
        for i in range(self.count):
            base = self.rows_at + i * self.size
            row = {}
            for name, kind, at in self.cols:
                p = base + at
                if kind == TEXT:
                    a, b = struct.unpack_from("<II", self.d, p)
                    s = self.rows_at + (a or b)
                    e = s
                    while self.d[e:e + 2] not in (b"\0\0", b""):
                        e += 2
                    row[name] = self.d[s:e].decode("utf-16le", "replace")
                else:
                    row[name] = struct.unpack_from({INT: "<I", FLOAT: "<f", BOOL: "<I", LONG: "<Q"}[kind], self.d, p)[0]
            yield row


def language(path):
    """en-US.bin -> {id: text}"""
    d = open(path, "rb").read()
    if d[:4] != b"XETL":
        raise ValueError("not a language .bin")
    # LTEX header: ..., entry count, entry offset, text size, text offset (last four u64 of the 0x60 header)
    count, at, _size, text = struct.unpack_from("<4Q", d, 0x40)
    out = {}
    for i in range(count):
        k, off = struct.unpack_from("<II", d, 0x60 + at + i * 8)
        s = 0x60 + text + off * 2
        e = s
        while d[e:e + 2] not in (b"\0\0", b""):
            e += 2
        out[k] = d[s:e].decode("utf-16le", "replace")
    return out


def main():
    a = sys.argv[1:]
    if not a:
        sys.exit(__doc__)
    t, cols, lang, limit, want = Table(a[0]), None, None, 50, {}
    i = 1
    while i < len(a):
        if a[i] == "-c": cols = a[i + 1].split(","); i += 1
        elif a[i] == "-l": lang = language(a[i + 1]); i += 1
        elif a[i] == "-n": limit = int(a[i + 1]); i += 1
        else:
            k, v = a[i].split("=", 1); want[k] = v
        i += 1
    if len(a) == 1:
        print(t.count, "rows, row size", t.size, "(columns use", str(t.used) + ")")
        print(", ".join(n for n, _, _ in t.cols))
        return
    for r in t:
        if all(str(r[k]) == v for k, v in want.items()):
            if lang:
                for k in r:
                    if k.lower().startswith("localizedtextid"): r[k] = lang.get(r[k], r[k])
            print(" | ".join(f"{k}={r[k]:.6g}" if isinstance(r[k], float) else f"{k}={r[k]}" for k in (cols or r)))
            limit -= 1
            if not limit: break


if __name__ == "__main__":
    main()
