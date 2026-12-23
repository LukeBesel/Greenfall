#!/usr/bin/env python3
"""Checks translation files before they are merged: nothing empty, the same %s, %d, {names}, [tags] and
line breaks as the English, and every Japanese or Chinese character in the game's own fonts.

Usage:  python3 tools/words/check.py tools/words/new/<branch>.json ...   (needs: pip install fonttools)
"""
import json
import os
import re
import sys

from fontTools.ttLib import TTFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FONTS = {"ja": "NotoSansJP-Subset", "zh_CN": "NotoSansSC-Subset"}
LANGS = ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]
MARKS = re.compile(r"%[-+0-9.]*[sdf]|%%|\{\w+\}|\[/?\w+\]|\n")


def glyphs(lang: str) -> set:
    folder = os.path.join(ROOT, "ui", "fonts", "cjk")
    name = next(f for f in sorted(os.listdir(folder)) if f.startswith(FONTS[lang]) and f.endswith((".otf", ".ttf", ".woff2")))
    return set(TTFont(os.path.join(folder, name)).getBestCmap())


def main() -> int:
    cover = {lang: glyphs(lang) for lang in FONTS}
    bad = 0
    for path in sys.argv[1:]:
        with open(path, encoding="utf-8") as fh:
            words = json.load(fh)
        for en, langs in words.items():
            for lang in LANGS:
                text = langs.get(lang, "")
                faults = []
                if not text:
                    faults.append("empty")
                elif sorted(MARKS.findall(en)) != sorted(MARKS.findall(text)):
                    faults.append("marks differ")
                if lang in cover:
                    lost = {c for c in text if ord(c) > 0x2E7F and ord(c) not in cover[lang]}
                    if lost:
                        faults.append("not in the font: " + "".join(sorted(lost)))
                for f in faults:
                    bad += 1
                    print("%s | %s | %s" % (lang, f, en[:70].replace("\n", " ")))
        print("%s: %d texts" % (os.path.basename(path), len(words)))
    print("%d faults" % bad)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
