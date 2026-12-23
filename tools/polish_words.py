#!/usr/bin/env python3
"""Applies the text edits in tools/words/polish/*.json: better English, better translations.

    python3 tools/polish_words.py [--dry] [--check]

Safe to run again at any time, for example after a merge clash was settled with the other side:
an edit is made only where the old text still stands, so newer words from someone else always stay.
It rewrites the sources, then runs tools/extract_strings.py, which fills the languages in.
  --dry    say what would change, write nothing
  --check  exit 1 if an edit file is broken (placeholders, tags, prompt key), write nothing

One file per piece of work:
  {"english": [{"old": "..", "new": "..", "in": "data/planets/ochre"}],
   "words": {"de": [{"id": "English text", "ctx": "", "was": "..", "now": ".."}]}}
"in" is optional: only files whose path starts with it. "was" is the translation the edit replaces
(leave it out for a new English text). A plural has a list in "was" and "now".
"""
from __future__ import annotations

import glob
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
FOLDER = os.path.join(HERE, "words", "polish")
SKIP_DIRS = {".git", ".godot", "addons", "locale", "screenshots", "docs", "words", ".l10n_work"}
LITERAL = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
SPEC = re.compile(r"%%|%[-+0]*(?:\d+|\*)?(?:\.\d+)?[sdcoxXfv]|\{[^{}\s]*\}")
TAG = re.compile(r"\[/?[a-z_]+(?:=[^\]]*)?\]")


def load() -> dict:
    """-> {file name: its edits}, in name order."""
    out = {}
    for path in sorted(glob.glob(os.path.join(FOLDER, "*.json"))):
        with open(path, encoding="utf-8") as fh:
            out[os.path.basename(path)] = json.load(fh)
    return out


def apply_translations(lang: str, tr: dict, edits: dict | None = None) -> int:
    """Puts the edits for `lang` into tr {(ctx, msgid): text}. Edits may build on each other, in any
    file order, so it goes round until nothing changes. Used by tools/extract_strings.py."""
    rows = [r for e in (load() if edits is None else edits).values() for r in e.get("words", {}).get(lang, [])]
    changed = 0
    for _ in range(5):
        n = 0
        for r in rows:
            key = (r.get("ctx", ""), r["id"])
            cur = tr.get(key)
            empty = not cur or (isinstance(cur, list) and not any(cur))
            if cur != r["now"] and (empty or ("was" in r and cur == r["was"])):
                tr[key] = r["now"]
                n += 1
        changed += n
        if not n:
            break
    return changed


def marks(s: str) -> tuple:
    found = SPEC.findall(s)
    return ([x for x in found if x[0] == "%"], sorted(x for x in found if x[0] == "{"), sorted(TAG.findall(s)),
            bool(re.match(r"E {3}\S", s)))


def problems(edits: dict) -> list[str]:
    bad = []
    for name, e in edits.items():
        for r in e.get("english", []):
            if marks(r["old"]) != marks(r["new"]):
                bad.append("%s: placeholders or tags differ: %r" % (name, r["new"]))
        for lang, rows in e.get("words", {}).items():
            for r in rows:
                for form in r["now"] if isinstance(r["now"], list) else [r["now"]]:
                    if not form.strip():
                        bad.append("%s %s: empty text for %r" % (name, lang, r["id"]))
                    elif marks(form) != marks(r["id"]) and not isinstance(r["now"], list):
                        bad.append("%s %s: placeholders or tags differ: %r" % (name, lang, form))
    return bad


def sources():
    for base, dirs, names in os.walk(ROOT):
        dirs[:] = sorted(d for d in dirs if d not in SKIP_DIRS)
        for name in sorted(names):
            rel = os.path.relpath(os.path.join(base, name), ROOT).replace(os.sep, "/")
            if name.endswith((".gd", ".tscn")) or (rel.startswith("data/") and name.endswith(".json")):
                yield rel


def apply_english(edits: dict, dry: bool) -> list[tuple[str, dict]]:
    """Whole string literals only. -> the edits whose old and new text both stand nowhere."""
    from extract_strings import gd_unescape
    rows = [(name, r) for name, e in edits.items() for r in e.get("english", [])]
    by_old: dict[str, list] = {}
    for _, r in rows:
        by_old.setdefault(r["old"], []).append(r)
    wanted = {r["new"] for _, r in rows}
    seen: set[str] = set()
    done: set[int] = set()
    files = 0
    for rel in sources():
        with open(os.path.join(ROOT, rel), encoding="utf-8", newline="") as fh:
            text = fh.read()

        def swap(m: re.Match) -> str:
            raw = m.group(1)
            t = gd_unescape(raw) if "\\" in raw else raw
            start = t
            for _ in range(5):  # an edit may build on another edit
                hit = next((r for r in by_old.get(t, []) if rel.startswith(r.get("in", ""))), None)
                if hit is None or hit["new"] == t:
                    break
                done.add(id(hit))
                t = hit["new"]
            if t in wanted:
                seen.add(t)
            if t == start:
                return m.group(0)
            return '"%s"' % t.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")

        out = LITERAL.sub(swap, text)
        if out != text:
            files += 1
            if not dry:
                with open(os.path.join(ROOT, rel), "w", encoding="utf-8", newline="") as fh:
                    fh.write(out)
    print("English: %d edits %s in %d files" % (len(done), "to make" if dry else "made", files))
    return [(name, r) for name, r in rows if id(r) not in done and r["new"] not in seen]


def main() -> int:
    sys.path.insert(0, HERE)
    edits = load()
    bad = problems(edits)
    for line in bad:
        print("BROKEN  " + line)
    if bad or "--check" in sys.argv:
        print("%d edit files, %d problems" % (len(edits), len(bad)))
        return 1 if bad else 0
    dry = "--dry" in sys.argv
    for name, r in apply_english(edits, dry):
        print("SKIPPED %s, the sentence was changed or removed since: %r" % (name, r["old"]))
    if dry:
        return 0
    import extract_strings
    sys.argv = sys.argv[:1]
    return extract_strings.main()


if __name__ == "__main__":
    sys.exit(main())
