#!/usr/bin/env python3
"""[O111] First divergence between two replay runs (tools/opus/o111/replay_probe.gd output).

  python3 -I diverge.py A.jsonl B.jsonl            first snapshot whose hash differs, and if both
                                                    files carry "kv" there, the first differing
                                                    object and field (sorted path order) plus a
                                                    count of all differing paths grouped by object.
  --at F        compare the kv of frame F (needs kv at F in both files)
  --json        machine-readable summary
"""
import json
import re
import sys


def load(path):
    head, rows = {}, {}
    for line in open(path):
        d = json.loads(line)
        if "f" not in d:
            head.update(d)
            continue
        rows[d["f"]] = d
    return head, rows


def obj_of(path):
    # live/<node path>/<field> -> node path; gs/<a>/<b>... -> gs/<a>/<b>
    if path.startswith("live/"):
        return path.rsplit("/", 1)[0]
    parts = re.split(r"[/\[]", path)
    return "/".join(parts[:3])


def kv_diff(a, b):
    keys = sorted(set(a) | set(b))
    out = []
    for k in keys:
        if k.startswith("wall/"):
            continue
        va, vb = a.get(k, "<absent>"), b.get(k, "<absent>")
        if va != vb:
            out.append((k, va, vb))
    return out


def main(argv):
    args = [x for x in argv if not x.startswith("--")]
    at = None
    if "--at" in argv:
        at = int(argv[argv.index("--at") + 1])
        args = [x for x in args if x != str(at)]
    ha, ra = load(args[0])
    hb, rb = load(args[1])
    res = {"head_a": ha, "head_b": hb, "frames_a": len(ra), "frames_b": len(rb)}
    common = sorted(set(ra) & set(rb))
    first = None
    last_ok = None
    for f in common:
        if at is not None and f != at:
            continue
        if ra[f]["h"] != rb[f]["h"]:
            first = f
            break
        last_ok = f
    res["last_equal_frame"] = last_ok
    res["first_diff_frame"] = first
    if first is not None and "kv" in ra[first] and "kv" in rb[first]:
        d = kv_diff(ra[first]["kv"], rb[first]["kv"])
        res["n_paths"] = len(d)
        res["first_path"] = d[0] if d else None
        by = {}
        for k, _, _ in d:
            by[obj_of(k)] = by.get(obj_of(k), 0) + 1
        res["objects"] = sorted(by.items(), key=lambda x: -x[1])[:25]
        res["sample"] = d[:40]
    if "--json" in argv:
        print(json.dumps(res, indent=1))
        return
    print("A boot %s | B boot %s; snapshots %d/%d" % (ha, hb, len(ra), len(rb)))
    print("last equal frame %s, first differing frame %s" % (last_ok, first))
    if "first_path" in res:
        print("first object.field (sorted): %s\n  A=%s\n  B=%s" % res["first_path"])
        print("%d differing paths; by object:" % res["n_paths"])
        for o, n in res["objects"]:
            print("  %5d  %s" % (n, o))
        for k, va, vb in res["sample"]:
            print("  %s: %s | %s" % (k, va[:80], vb[:80]))


if __name__ == "__main__":
    main(sys.argv[1:])
