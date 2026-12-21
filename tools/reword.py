#!/usr/bin/env python3
"""Apply a table of English rewrites to the game's sources (track G10, words).

    python3 tools/reword.py docs/qa/words/stage1.txt [--dry] [--skip PATH ...]

Table: one rewrite per line, `old ==> new`, both written as they stand in the source
(with \\" and \\n escapes, as in locale/greenfall.pot). Lines starting with # and empty lines
are ignored. Only whole string literals are replaced ("old" -> "new"), in *.gd, *.tscn and
data/*.json, so a word inside a longer string or an id is never touched.

After it: python3 tools/extract_strings.py, then fill the six languages
(docs/LOCALIZATION.md "Filling a content drop").
"""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKIP_DIRS = {".git", ".godot", "addons", "locale", "screenshots", "docs", ".l10n_work"}


def table(path):
    rows = []
    for n, line in enumerate(open(path, encoding="utf-8"), 1):
        line = line.rstrip("\n")
        if not line.strip() or line.startswith("#"):
            continue
        if " ==> " not in line:
            sys.exit("%s:%d: no ' ==> '" % (path, n))
        old, new = line.split(" ==> ", 1)
        rows.append((old, new))
    return rows


def files(skip):
    for base, dirs, names in os.walk(ROOT):
        dirs[:] = [d for d in dirs if d not in SKIP_DIRS]
        for name in names:
            p = os.path.join(base, name)
            rel = os.path.relpath(p, ROOT)
            if rel in skip:
                continue
            if name.endswith((".gd", ".tscn")) or (rel.startswith("data" + os.sep) and name.endswith(".json")):
                yield p, rel


def main():
    args = sys.argv[1:]
    dry = "--dry" in args
    skip = set()
    if "--skip" in args:
        i = args.index("--skip")
        skip = set(args[i + 1:])
        args = args[:i]
    paths = [a for a in args if not a.startswith("--")]
    if len(paths) != 1:
        sys.exit(__doc__)
    rows = table(paths[0])
    hits = {old: [] for old, _ in rows}
    for p, rel in files(skip):
        text = open(p, encoding="utf-8").read()
        out = text
        for old, new in rows:
            a = '"%s"' % old
            if a in out:
                hits[old].append("%s x%d" % (rel, out.count(a)))
                out = out.replace(a, '"%s"' % new)
        if out != text and not dry:
            open(p, "w", encoding="utf-8").write(out)
    missed = 0
    for old, new in rows:
        if not hits[old]:
            missed += 1
            print("NOT FOUND: %s" % old)
        elif dry:
            print("%s\n   -> %s\n   in %s" % (old, new, ", ".join(hits[old])))
    print("%d rewrites, %d not found%s" % (len(rows), missed, " (dry run)" if dry else ""))
    return 1 if missed else 0


if __name__ == "__main__":
    sys.exit(main())
