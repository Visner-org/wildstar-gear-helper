#!/usr/bin/env python3
"""htm2txt.py <folder of the unpacked .chm> <out folder>: each help page as plain text, for grep."""
import html, os, re, sys
src, out = sys.argv[1:3]
for d, _, fs in os.walk(src):
    for f in fs:
        if not f.lower().endswith((".htm", ".html")):
            continue
        raw = open(os.path.join(d, f), "rb").read()
        s = raw.decode("utf-8-sig", "replace")
        s = re.sub(r"(?is)<(script|style|head).*?</\1>", "", s)
        s = re.sub(r"\s+", " ", s)
        s = re.sub(r"(?i)</t[dh]>\s*", " | ", s)
        s = re.sub(r"(?i)<(br|/p|/tr|/h\d|/li|/div|/pre)[^>]*>", "\n", s)
        s = html.unescape(re.sub(r"<[^>]+>", "", s))
        s = re.sub(r"[ \t\xa0]+", " ", s)
        s = re.sub(r"\n\s*\n+", "\n", s)
        to = os.path.join(out, os.path.relpath(os.path.join(d, f), src))[:-4].rstrip(".") + ".txt"
        os.makedirs(os.path.dirname(to), exist_ok=True)
        open(to, "w").write(s)
