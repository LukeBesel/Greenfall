#!/usr/bin/env python3
"""How a word or a name was translated so far: every English text that matches, with its six translations.

Usage:  python3 tools/words/look_up.py "North Quay" "[Bb]ale"   (regular expressions; the 8 shortest matches each)
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from extract_strings import LOCALE_DIR, read_po  # noqa: E402

LANGS = ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]


def main() -> None:
    po = {lang: read_po(os.path.join(LOCALE_DIR, lang + ".po"))[0] for lang in LANGS}
    for pattern in sys.argv[1:]:
        hits = sorted((k for k in po["de"] if re.search(pattern, k[1])), key=lambda k: len(k[1]))
        for k in hits[:8]:
            print(k[1])
            for lang in LANGS:
                print("    %-5s %s" % (lang, po[lang].get(k) or "-"))


if __name__ == "__main__":
    main()
