#!/usr/bin/env python3
"""O116: extract every runtime translation formatter call from GDScript sources.

Usage: python3 -I tools/opus/o116/extract_calls.py <repo root> <out.json>

Finds  tr("m"[, "ctx"]) % ARGS,  TranslationServer.translate("m"[, "ctx"]) % ARGS,  _t("m"[, "ctx"]) % ARGS,
       tr_n / TranslationServer.translate_plural("s", "p", N[, "ctx"]) [% ARGS]   (also without %: returned patterns)
       tr / translate / _t("m") .format({...})
and records file, line, msgid, plural, ctx, argc (top-level items of a [...] literal; 1 for a scalar;
null when ARGS is a bare name that may hold an Array) and the literal {keys} passed to .format.
"""
import json, os, re, sys

SKIP = ("addons/", "tests/", "tools/", ".godot/")
STR = r'"((?:[^"\\]|\\.)*)"'
HEAD = re.compile(r'(?<![\w.])(tr|TranslationServer\.translate|_t|tr_n|TranslationServer\.translate_plural)\(\s*' + STR)


def unescape(s):
    out, i = [], 0
    while i < len(s):
        c = s[i]
        if c == "\\" and i + 1 < len(s):
            n = s[i + 1]
            if n == "u":
                out.append(chr(int(s[i + 2:i + 6], 16))); i += 6; continue
            if n == "U":
                out.append(chr(int(s[i + 2:i + 8], 16))); i += 8; continue
            out.append({"n": "\n", "t": "\t", "r": "\r", '"': '"', "\\": "\\", "'": "'"}.get(n, "\\" + n)); i += 2; continue
        out.append(c); i += 1
    return "".join(out)


def skip_ws(src, i):
    while i < len(src) and src[i] in " \t\\\n":
        i += 1
    return i


def match_close(src, i):
    """src[i] is an opener; return index after its matching closer, and top-level comma count."""
    pairs = {"(": ")", "[": "]", "{": "}"}
    stack, commas, j, items_seen = [src[i]], 0, i + 1, False
    while j < len(src) and stack:
        c = src[j]
        if c in "\"'":
            q = c; j += 1
            while j < len(src) and src[j] != q:
                j += 2 if src[j] == "\\" else 1
        elif c == "#":
            while j < len(src) and src[j] != "\n":
                j += 1
            continue
        elif c in pairs:
            stack.append(c)
        elif c in ")]}":
            stack.pop()
        elif c == "," and len(stack) == 1:
            commas += 1
        elif len(stack) == 1 and not c.isspace():
            items_seen = True
        j += 1
    return j, commas, items_seen


def parse_args(src, i):
    """Strings after the first one inside the call: returns (list of literal strings or None, index after ')')."""
    end, _, _ = match_close(src, i)
    inner = src[i + 1:end - 1]
    return inner, end


def main():
    root, out = sys.argv[1], sys.argv[2]
    calls = []
    for dp, _, fs in os.walk(root):
        for f in fs:
            if not f.endswith(".gd"):
                continue
            p = os.path.join(dp, f)
            rel = os.path.relpath(p, root).replace(os.sep, "/")
            if rel.startswith(SKIP):
                continue
            src = open(p, encoding="utf-8").read()
            for m in HEAD.finditer(src):
                fn = m.group(1)
                open_paren = src.index("(", m.start())
                inner, end = parse_args(src, open_paren)
                lits = [unescape(x) for x in re.findall(STR, inner)]
                plural = fn in ("tr_n", "TranslationServer.translate_plural")
                rec = {"file": rel, "line": src.count("\n", 0, m.start()) + 1, "fn": fn,
                       "msgid": lits[0] if lits else "", "plural": None, "ctx": "", "argc": None, "op": "", "keys": []}
                if plural:
                    if len(lits) < 2:
                        continue  # dynamic plural: not a literal
                    rec["plural"] = lits[1]
                    rec["ctx"] = lits[2] if len(lits) > 2 else ""
                else:
                    if len(lits) > 1:
                        rec["ctx"] = lits[1]
                    # a call whose first argument is not a literal (tr(str(x))) is matched only when it starts with a literal
                    first = inner.strip()
                    if not first.startswith('"') or re.match(STR + r'\s*[+%]', first):
                        continue  # concatenated / pre-formatted msgid: not a static key
                j = skip_ws(src, end)
                if src.startswith("%", j) and not src.startswith("%=", j):
                    rec["op"] = "%"
                    k = skip_ws(src, j + 1)
                    if k < len(src) and src[k] == "[":
                        e, commas, _ = match_close(src, k)
                        body = src[k + 1:e - 1].strip()
                        rec["argc"] = 0 if not body else commas + (0 if body.endswith(",") else 1)
                        rec["bracket"] = True
                    else:
                        rec["bracket"] = False  # one value, or a name holding an Array (decided against the msgid)
                elif src.startswith(".format(", j):
                    rec["op"] = "format"
                    k = j + len(".format(")
                    k = skip_ws(src, k)
                    if src[k] == "{":
                        e, _, _ = match_close(src, k)
                        rec["keys"] = re.findall(r'"([A-Za-z_][\w]*)"\s*:', src[k:e])
                    else:
                        rec["keys"] = None
                calls.append(rec)
    calls.sort(key=lambda r: (r["file"], r["line"]))
    json.dump({"calls": calls}, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    print("%d calls (%d %%, %d format, %d plural)" % (len(calls), sum(1 for c in calls if c["op"] == "%"),
          sum(1 for c in calls if c["op"] == "format"), sum(1 for c in calls if c["plural"] is not None)))


main()
