#!/usr/bin/env python3
"""Reads WildStar's packed game data (Patch/*.index + *.archive). Read-only on the game.

  wsarchive.py ls  <ClientData.index> <regex>
  wsarchive.py get <ClientData.index> <regex> <out folder>   (checks each file's SHA-1)

What it writes is copyrighted game data: keep it in ~/.cache/wildstar-extract, never in a project.
Layout learned from NexusForever's Nexus.Archive; this code is our own.
"""
import hashlib, lzma, mmap, os, re, struct, sys, zlib


class Pack:
    """'PACK' container: a header, then a table of (offset, size) blocks."""
    def __init__(self, path):
        with open(path, "rb") as f:
            self.m = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
        magic, version = struct.unpack_from("<4sI", self.m, 0)
        if magic != b"KCAP" or version != 1:
            raise ValueError("not a PACK v1 file: " + path)
        self.table, self.count, self.root = struct.unpack_from("<QQQ", self.m, 536)

    def block(self, i):
        if not 0 <= i < self.count:
            raise IndexError(i)
        off, size = struct.unpack_from("<QQ", self.m, self.table + 16 * i)
        return self.m[off:off + size]


def walk(pack, index, prefix=""):
    b = pack.block(index)
    if len(b) < 8:
        return
    dirs, files = struct.unpack_from("<II", b, 0)
    names = 8 + dirs * 8 + files * 56

    def name(at):
        at += names
        return b[at:b.index(b"\0", at)].decode("utf-8", "replace")
    for i in range(files):
        at, flags, _t, size, packed, sha, _u = struct.unpack_from("<IIQQQ20sI", b, 8 + dirs * 8 + i * 56)
        yield prefix + name(at), flags, size, packed, sha
    for i in range(dirs):
        at, nxt = struct.unpack_from("<II", b, 8 + i * 8)
        yield from walk(pack, nxt, prefix + name(at) + "/")


def open_index(path):
    p = Pack(path)
    magic, _v, build, root = struct.unpack_from("<4s3I", p.block(p.root), 0)
    if magic != b"XDIA":
        raise ValueError("no AIDX root")
    return p, build, root


class Archive:
    def __init__(self, path):
        self.p = Pack(path)
        root = self.p.block(self.p.root)
        magic, _v, n, table = struct.unpack_from("<4s3I", root, 0)
        if magic != b"CRAA":
            raise ValueError("no AARC root")
        t = self.p.block(table)
        self.by_sha = {}
        for i in range(n):
            idx, sha, _size = struct.unpack_from("<I20sQ", t, i * 32)
            self.by_sha[sha] = idx

    def read(self, flags, size, sha):
        raw = self.p.block(self.by_sha[sha])
        if hashlib.sha1(raw).digest() != sha:   # the SHA-1 is of the packed bytes
            raise ValueError("SHA-1 mismatch")
        if flags & 4:
            props = raw[0]
            filt = {"id": lzma.FILTER_LZMA1, "lc": props % 9, "lp": props // 9 % 5, "pb": props // 45,
                    "dict_size": struct.unpack_from("<I", raw, 1)[0]}
            out = lzma.LZMADecompressor(lzma.FORMAT_RAW, filters=[filt]).decompress(raw[5:], size)
        elif flags & 2:
            out = zlib.decompress(raw)
        else:
            out = raw[:size]
        if len(out) != size:
            raise ValueError("size mismatch")
        return out


def main():
    if len(sys.argv) < 4 or sys.argv[1] not in ("ls", "get"):
        sys.exit(__doc__)
    pack, build, root = open_index(sys.argv[2])
    want = re.compile(sys.argv[3], re.I)
    found = [e for e in walk(pack, root) if want.search(e[0])]
    print("build", build, "-", len(found), "files", file=sys.stderr)
    if sys.argv[1] == "ls":
        for path, flags, size, _p, _s in found:
            print(size, flags, path)
        return
    out = os.path.realpath(sys.argv[4])
    arc = Archive(sys.argv[2][:-len("index")] + "archive")
    good = bad = 0
    for path, flags, size, _p, sha in found:
        to = os.path.realpath(os.path.join(out, path.replace("\\", "/")))
        if not to.startswith(out + os.sep):
            print("skipped unsafe name", path, file=sys.stderr)
            continue
        try:
            data = arc.read(flags, size, sha)
        except Exception as e:
            bad += 1
            print("BAD", path, repr(e), file=sys.stderr)
            continue
        os.makedirs(os.path.dirname(to), exist_ok=True)
        with open(to, "wb") as f:
            f.write(data)
        good += 1
    print("good (SHA-1 and size matched):", good, "bad:", bad, file=sys.stderr)


main()
