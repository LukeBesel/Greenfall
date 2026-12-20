# X008: list (file, test) pairs that failed in a GUT log (colour codes stripped first).
import re, sys
cur = t = None; out = set()
for l in open(sys.argv[1], errors="replace"):
    l = re.sub(r"\x1b\[[0-9;]*m", "", l)
    m = re.match(r"^(res://tests/\S+\.gd)", l)
    if m: cur = m.group(1)
    m = re.match(r"^[*-] (test_\S+)", l)
    if m: t = m.group(1)
    if "[Failed]" in l: out.add((cur, t))
for x in sorted(out): print("%s :: %s" % x)
