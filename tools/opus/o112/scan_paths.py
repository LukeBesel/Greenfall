#!/usr/bin/env python3
"""O112: static audit of res:// paths for Linux case sensitivity, case-folding collisions,
.gdignore'd targets, uid mismatches and raw (non-resource) files missing from export filters.

Usage: python3 -I tools/opus/o112/scan_paths.py [repo_root] [--json out.json]
Reads only; writes nothing unless --json is given. Exit code 1 when a hard finding exists.
"""
import fnmatch, json, os, re, subprocess, sys

root = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else ".")
out_json = sys.argv[sys.argv.index("--json") + 1] if "--json" in sys.argv else None

tracked = subprocess.run(["git", "-C", root, "ls-files", "-z"], capture_output=True, check=True).stdout.decode().split("\0")
tracked = [t for t in tracked if t]
files = set(tracked)
dirs = set()
for t in tracked:
    p = os.path.dirname(t)
    while p:
        dirs.add(p); p = os.path.dirname(p)
lower_files = {}
for t in tracked:
    lower_files.setdefault(t.lower(), []).append(t)
lower_dirs = {}
for d in dirs:
    lower_dirs.setdefault(d.lower(), set()).add(d)

gdignored = sorted(os.path.dirname(t) for t in tracked if os.path.basename(t) == ".gdignore")
def ignored(p):
    return any(p == g or p.startswith(g + "/") for g in gdignored)

# export include filter (all presets share one in this repo; take the union)
inc, exc = set(), set()
try:
    for line in open(os.path.join(root, "export_presets.cfg"), encoding="utf-8"):
        m = re.match(r'(include|exclude)_filter="(.*)"', line.strip())
        if m:
            for pat in m.group(2).split(","):
                if pat.strip():
                    (inc if m.group(1) == "include" else exc).add(pat.strip())
except FileNotFoundError:
    pass
def godot_match(path, pat):  # String.matchn: case-insensitive, * crosses '/'
    return fnmatch.fnmatchcase(path.lower(), pat.lower()) or fnmatch.fnmatchcase(("res://" + path).lower(), pat.lower())

# extensions Godot loads as resources without an .import (exported under all_resources)
NATIVE = {"gd", "tscn", "tres", "res", "gdshader", "gdshaderinc", "json", "po", "pot", "theme", "material", "scn", "uid", "cfg", "translation"}
RAW_READ = re.compile(r"(FileAccess\.(open|get_file_as_string|get_file_as_bytes)|Image\.load_from_file|load_from_file|read_json|credits|entries)\s*\(")

findings = {"case_mismatch": [], "missing": [], "gdignored_target": [], "raw_not_exported": [],
            "excluded_by_filter": [], "dynamic": [], "casefold_collision": [], "uid_mismatch": []}

# 1) case-fold collisions among tracked files
for low, lst in lower_files.items():
    if len(lst) > 1:
        findings["casefold_collision"].append(lst)
for low, s in lower_dirs.items():
    if len(s) > 1:
        findings["casefold_collision"].append(sorted(s))

LIT = re.compile(r'res://[^"\'\s\)\]\}>,]*')
SCAN_EXT = (".gd", ".tscn", ".tres", ".json", ".cfg", ".godot", ".gdshader", ".gdshaderinc", ".import")
def skip_src(t):
    return t.startswith(("addons/", ".godot/")) or ignored(t)

refs = []  # (src, line, path)
for t in tracked:
    if not t.endswith(SCAN_EXT) or skip_src(t):
        continue
    try:
        text = open(os.path.join(root, t), encoding="utf-8", errors="replace").read()
    except (IsADirectoryError, FileNotFoundError):
        continue
    for i, line in enumerate(text.splitlines(), 1):
        for m in LIT.finditer(line):
            refs.append((t, i, m.group(0), line))

def classify(src, ln, p, line):
    rel = p[len("res://"):].rstrip(".")
    is_test = src.startswith(("tests/", "tools/"))
    if rel == "" or any(c in rel for c in "%{+$") or rel.endswith("/") or "*" in rel:
        if rel and not rel.endswith("/") and not any(c in rel for c in "%{+$*"):
            pass
        stem = re.split(r"[%{+$*]", rel)[0]
        stem_dir = stem if stem.endswith("/") else os.path.dirname(stem)
        stem_dir = stem_dir.rstrip("/")
        ok = stem_dir == "" or stem_dir in dirs
        cm = None
        if not ok and stem_dir.lower() in lower_dirs:
            cm = sorted(lower_dirs[stem_dir.lower()])
        findings["dynamic"].append({"src": src, "line": ln, "lit": p, "dir_exists": ok, "case_dir": cm, "test": is_test})
        if cm:
            findings["case_mismatch"].append({"src": src, "line": ln, "lit": p, "actual": cm, "test": is_test})
        return
    if rel in files or rel in dirs:
        target = rel
    elif rel.lower() in lower_files or rel.lower() in lower_dirs:
        actual = lower_files.get(rel.lower()) or sorted(lower_dirs[rel.lower()])
        findings["case_mismatch"].append({"src": src, "line": ln, "lit": p, "actual": actual, "test": is_test})
        return
    else:
        # user-generated, or written at runtime (tools/test outputs) -> missing
        if rel.startswith(".godot/"): return
        findings["missing"].append({"src": src, "line": ln, "lit": p, "test": is_test, "code": line.strip()[:140]})
        return
    if ignored(target):
        findings["gdignored_target"].append({"src": src, "line": ln, "lit": p, "test": is_test})
    ext = target.rsplit(".", 1)[-1].lower() if "." in os.path.basename(target) else ""
    if target in files and ext and ext not in NATIVE and (target + ".import") not in files:
        if not any(godot_match(target, pat) for pat in inc):
            findings["raw_not_exported"].append({"src": src, "line": ln, "lit": p, "test": is_test})
    if target in files and any(godot_match(target, pat) for pat in exc):
        findings["excluded_by_filter"].append({"src": src, "line": ln, "lit": p, "test": is_test})

for r in refs:
    classify(*r)

# 4) uid:// references in scenes vs the target's own uid
uid_of = {}
for t in tracked:
    full = os.path.join(root, t)
    if t.endswith(".uid"):
        uid_of[t[:-4]] = open(full, encoding="utf-8").read().strip()
    elif t.endswith(".import"):
        m = re.search(r'^uid="(uid://[^"]+)"', open(full, encoding="utf-8", errors="replace").read(), re.M)
        if m: uid_of[t[:-7]] = m.group(1)
    elif t.endswith((".tscn", ".tres")):
        m = re.search(r'^\[gd_(?:scene|resource)[^\]]*uid="(uid://[^"]+)"', open(full, encoding="utf-8", errors="replace").read(), re.M)
        if m: uid_of[t] = m.group(1)
EXT_RES = re.compile(r'\[ext_resource[^\]]*?uid="(uid://[^"]+)"[^\]]*?path="res://([^"]+)"')
for t in tracked:
    if t.endswith((".tscn", ".tres")) and not skip_src(t):
        for i, line in enumerate(open(os.path.join(root, t), encoding="utf-8", errors="replace"), 1):
            m = EXT_RES.search(line)
            if m and m.group(2) in uid_of and uid_of[m.group(2)] != m.group(1):
                findings["uid_mismatch"].append({"src": t, "line": i, "path": m.group(2), "ref_uid": m.group(1), "own_uid": uid_of[m.group(2)]})

summary = {k: len(v) for k, v in findings.items()}
summary["refs_scanned"] = len(refs)
summary["tracked_files"] = len(tracked)
hard = [x for x in findings["case_mismatch"] if not x["test"]] + [x for x in findings["raw_not_exported"] if not x["test"]] \
     + findings["casefold_collision"]  # gdignored targets: dev outputs, informational
summary["hard_game"] = len(hard)
print(json.dumps(summary, indent=1))
for k in ("casefold_collision", "case_mismatch", "gdignored_target", "raw_not_exported", "excluded_by_filter", "uid_mismatch"):
    for x in findings[k]:
        print(k, json.dumps(x))
for x in findings["missing"]:
    print("missing", json.dumps(x))
if out_json:
    json.dump({"summary": summary, "findings": findings}, open(out_json, "w"), indent=1)
sys.exit(1 if hard else 0)
