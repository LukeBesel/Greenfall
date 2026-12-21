#!/usr/bin/env python3
"""Resolve a merge conflict in locale/*.po by keeping every translation from both sides.

    python3 tools/l10n_union.py            # during a conflicted `git merge`

For each language: takes our side of the file, rebuilds it from the current sources (as
tools/extract_strings.py does) and fills every string we have no translation for from their
side. Our translation wins where both sides have one. Then `git add locale` and commit.
"""
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import extract_strings as ex  # noqa: E402


def full(v) -> bool:
    return bool((isinstance(v, str) and v) or (isinstance(v, list) and any(v)))


def side(n: int, rel: str, out: str) -> None:
    with open(out, "wb") as fh:
        fh.write(subprocess.run(["git", "show", ":%d:%s" % (n, rel)], cwd=ex.ROOT, check=True, capture_output=True).stdout)


def main() -> int:
    tmp = os.path.join(ex.ROOT, ".l10n_work", "union")
    os.makedirs(tmp, exist_ok=True)
    langs = [f[:-3] for f in sorted(os.listdir(ex.LOCALE_DIR)) if f.endswith(".po") and f != "pseudo.po"]
    for l in langs:
        rel = "locale/%s.po" % l
        side(3, rel, os.path.join(tmp, l + ".theirs.po"))
        side(2, rel, os.path.join(ex.LOCALE_DIR, l + ".po"))
    for f in ("greenfall.pot", "pseudo.po"):
        subprocess.run(["git", "checkout", "--ours", "locale/" + f], cwd=ex.ROOT, capture_output=True)
    cat = ex.build()
    for l in langs:
        p = os.path.join(ex.LOCALE_DIR, l + ".po")
        tr, head = ex.read_po(p)
        theirs, _ = ex.read_po(os.path.join(tmp, l + ".theirs.po"))
        n = 0
        for k in cat.entries:
            if not full(tr.get(k)) and full(theirs.get(k)):
                tr[k] = theirs[k]
                n += 1
        plural = head.get("Plural-Forms", "nplurals=2; plural=(n != 1);").rstrip(";") + ";"
        obsolete = {k: v for k, v in tr.items() if k not in cat.entries}
        pre = []
        with open(p, encoding="utf-8") as fh:
            for line in fh:
                if not line.startswith("# "):
                    break
                pre.append(line)
        with open(p, "w", encoding="utf-8") as fh:
            fh.write(ex.write_po(p, cat, head.get("Language", l), plural, tr, obsolete, preamble="".join(pre)))
        missing = sum(1 for k in cat.entries if not full(tr.get(k)))
        print("%s: %d filled from their side, %d still untranslated" % (l, n, missing))
    print("now: python3 tools/extract_strings.py && git add locale")
    return 0


if __name__ == "__main__":
    sys.exit(main())
