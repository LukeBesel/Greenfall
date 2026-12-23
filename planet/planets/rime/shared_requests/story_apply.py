#!/usr/bin/env python3
"""[rime-story] Copies Rime's story data (data/planets/rime/*.json) into the shared files the game
reads today: data/rime_route.json, data/planets.json (rime.hubs desc/reason/hint), data/chapters.json
("rime") and data/story_arc.json (planets.rime arrive/leave). Text edits only, so the shared
files keep their layout. Run from the repo root; running it twice changes nothing more.
story_apply.patch is this script's result as a diff."""
import json, re, sys

SRC = "data/planets/rime/"


def q(s):
    return json.dumps(s, ensure_ascii=False)


def main():
    # 1. the card chain
    route = open(SRC + "route.json", encoding="utf-8").read()
    open("data/rime_route.json", "w", encoding="utf-8").write(route)

    # 2. hubs: desc replaced, reason and hint added after it
    hubs = {h["id"]: h for h in json.load(open(SRC + "planet.json", encoding="utf-8"))["hubs"]}
    lines = open("data/planets.json", encoding="utf-8").read().split("\n")
    out, cur, i = [], None, 0
    while i < len(lines):
        ln = lines[i]
        m = re.match(r'^(\s*)"id": "([a-z_0-9]+)",?$', ln)
        if m and m.group(2) in hubs:
            cur = hubs[m.group(2)]
        m2 = re.match(r'^(\s*)"(desc|reason|hint)": ".*"(,?)$', ln)
        if cur is not None and m2:
            if m2.group(2) == "desc":
                ind = m2.group(1)
                comma = m2.group(3)
                # drop a reason/hint written by an earlier run (the last one knows the comma)
                while i + 1 < len(lines) and re.match(r'^\s*"(reason|hint)": ', lines[i + 1]):
                    i += 1
                    comma = "," if lines[i].rstrip().endswith(",") else ""
                out.append('%s"desc": %s,' % (ind, q(cur["desc"])))
                out.append('%s"reason": %s,' % (ind, q(cur["reason"])))
                out.append('%s"hint": %s%s' % (ind, q(cur["hint"]), comma))
                cur = None
            i += 1
            continue
        out.append(ln)
        i += 1
    open("data/planets.json", "w", encoding="utf-8").write("\n".join(out))

    # 3. chapters
    ch = json.load(open(SRC + "chapters.json", encoding="utf-8"))["chapters"]
    txt = open("data/chapters.json", encoding="utf-8").read()
    if '"rime": [' not in txt:
        body = ",\n".join(
            "    {\n" + ",\n".join('      %s: %s' % (q(k), q(c[k])) for k in ("id", "title", "starts_at", "line", "done")) + "\n    }"
            for c in ch)
        end = txt.rstrip().rfind("]")
        txt = txt[:end + 1] + ',\n  "rime": [\n' + body + "\n  ]\n}\n"
        open("data/chapters.json", "w", encoding="utf-8").write(txt)

    # 4. WREN's planet lines
    st = json.load(open(SRC + "story.json", encoding="utf-8"))
    arc = open("data/story_arc.json", encoding="utf-8").read()
    a, b = arc.index('"rime": {'), arc.index('"anvil": {')
    block = arc[a:b]
    for k in ("arrive", "leave"):
        block = re.sub(r'"%s": \[.*\]' % k, lambda _m: '"%s": [%s]' % (k, ", ".join(q(x) for x in st[k])), block)
    open("data/story_arc.json", "w", encoding="utf-8").write(arc[:a] + block + arc[b:])


if __name__ == "__main__":
    sys.exit(main())
