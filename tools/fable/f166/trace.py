#!/usr/bin/env python3
"""F166: case-sensitive export dependency trace for the shipped game.

An exported pack is case-sensitive on every platform, and so is Linux. The editor on a Mac or
Windows disk is not: a path with the wrong case, or a file the export filter leaves out, works
there and fails for players. This traces every res:// path the shipped files name (fixed, and
built at run time), checks each against the exact file list and against the files a native
`--export-pack` stored, emulates a case-insensitive disk to find paths that only work there, and
reports each unresolved path once, with the shortest chain from the game's entry points.

  python3 tools/fable/f166/trace.py                       # repository only
  python3 tools/fable/f166/trace.py --export-log LOG      # plus what the pack really holds
  python3 tools/fable/f166/trace.py --json out.json
  python3 tools/fable/f166/trace.py --selftest            # a planted tree: every problem found
"""
import argparse
import fnmatch
import json
import re
import subprocess
import sys
from collections import defaultdict, deque
from pathlib import Path

SCAN = {".gd", ".tscn", ".tres", ".gdshader", ".gdshaderinc", ".json", ".cfg", ".godot"}
LITERAL = re.compile(r'''(?<![A-Za-z0-9_])["']((?:res://)[^"'\n]*)["']''')
RELATIVE = re.compile(r'''\b(?:preload|load)\(\s*["']((?!res://|user://|uid://)[^"'%\n]+\.[a-z0-9]+)["']\s*\)''')
PLACE = re.compile(r"%[-+0 #]*\d*(?:\.\d+)?[sdifxXc]|\{[^{}]*\}")
CLASS = re.compile(r"^class_name\s+([A-Za-z_][A-Za-z0-9_]*)", re.M)
WORD = re.compile(r"[A-Z][A-Za-z0-9_]+")
STORED = re.compile(r"Storing File: (res://[^\x1b\s]+)")
# A path joined from parts on one line: "res://a/" + x + ".json", "res://a/".path_join(x)
TAIL = re.compile(r'''^\s*(?:\+\s*[^"'\n]*?\+\s*["']([^"'\n]*)["']|\.path_join\()''')


def files_of(root):
    try:
        out = subprocess.run(["git", "-C", str(root), "ls-files"], capture_output=True, text=True, check=True).stdout
        names = [n for n in out.splitlines() if n]
        if names:
            return names
    except (subprocess.CalledProcessError, FileNotFoundError):
        pass
    return [str(p.relative_to(root)) for p in root.rglob("*") if p.is_file() and ".godot/" not in str(p)]


def filters(root, preset):
    """include and exclude globs of one export preset."""
    cfg = root / "export_presets.cfg"
    inc, exc = [], []
    if not cfg.exists():
        return inc, exc
    block = None
    for line in cfg.read_text().splitlines():
        if line.startswith("[preset."):
            block = None
        if line.startswith("name="):
            block = line.split("=", 1)[1].strip('"')
        if block == preset and line.startswith("include_filter="):
            inc = [g.strip() for g in line.split("=", 1)[1].strip('"').split(",") if g.strip()]
        if block == preset and line.startswith("exclude_filter="):
            exc = [g.strip() for g in line.split("=", 1)[1].strip('"').split(",") if g.strip()]
    return inc, exc


class Trace:
    def __init__(self, root, preset="Linux", export_log=None):
        self.root = Path(root)
        self.names = files_of(self.root)
        self.exact = set(self.names)
        self.lower = defaultdict(list)
        for n in self.names:
            self.lower[n.lower()].append(n)
        self.dirs = set()
        for n in self.names:
            parts = n.split("/")[:-1]
            for i in range(1, len(parts) + 1):
                self.dirs.add("/".join(parts[:i]))
        self.dirs_lower = defaultdict(set)
        for d in self.dirs:
            self.dirs_lower[d.lower()].add(d)
        self.include, self.exclude = filters(self.root, preset)
        self.stored = None
        if export_log:
            self.stored = set(m.group(1)[6:] for m in STORED.finditer(Path(export_log).read_text(errors="replace")))
        self.refs = []  # (from file, line no, kind, path or pattern)
        self.edges = defaultdict(set)
        self.classes = {}
        self.findings = []

    # --- what ships -------------------------------------------------------------------------
    def excluded(self, name):
        return any(fnmatch.fnmatch(name, g) for g in self.exclude)

    def shipped_source(self, name):
        return Path(name).suffix in SCAN and not self.excluded(name) and not name.startswith(".")

    def in_pack(self, name):
        """True, False, or None when no export log was given."""
        if self.stored is None:
            return None
        return name in self.stored or name + ".import" in self.stored or name + ".remap" in self.stored

    # --- reading ----------------------------------------------------------------------------
    def scan(self):
        texts = {}
        for name in self.names:
            if not self.shipped_source(name):
                continue
            try:
                texts[name] = (self.root / name).read_text(errors="replace")
            except OSError:
                continue
            if name.endswith(".gd"):
                for m in CLASS.finditer(texts[name]):
                    self.classes[m.group(1)] = name
        for name, text in texts.items():
            here = str(Path(name).parent)
            for no, line in enumerate(text.splitlines(), 1):
                if name.endswith(".gd") and line.lstrip().startswith("#"):
                    continue
                for m in LITERAL.finditer(line):
                    raw = m.group(1)[6:]
                    rest = line[m.end():]
                    tail = TAIL.match(rest)
                    if tail is not None:
                        raw = raw + "*" + (tail.group(1) or "")
                    elif rest.lstrip().startswith("%") or PLACE.search(raw):
                        raw = PLACE.sub("*", raw)
                    self.add(name, no, raw)
                for m in RELATIVE.finditer(line):
                    rel = m.group(1)
                    self.add(name, no, rel if here == "." else str(Path(here) / rel))
            if name.endswith(".gd"):
                for w in set(WORD.findall(text)):
                    if w in self.classes and self.classes[w] != name:
                        self.edges[name].add(self.classes[w])
        return self

    def add(self, src, no, raw):
        raw = raw.split("::")[0]
        if not raw or raw == "*":
            return
        if "*" in raw:
            self.refs.append((src, no, "dynamic", raw))
        elif raw.endswith("/") or raw in self.dirs or raw.lower() in self.dirs_lower:
            self.refs.append((src, no, "dir", raw.rstrip("/")))
        else:
            self.refs.append((src, no, "file", raw))

    # --- checking ---------------------------------------------------------------------------
    def check(self, values=()):
        seen = set()
        for src, no, kind, path in self.refs:
            key = (src, kind, path)
            if key in seen:
                continue
            seen.add(key)
            if kind == "file":
                self.check_file(src, no, path)
            elif kind == "dir":
                self.check_dir(src, no, path)
            else:
                self.check_dynamic(src, no, path, values)
        return self

    def note(self, problem, src, no, path, detail=""):
        self.findings.append({"problem": problem, "from": src, "line": no, "path": path, "detail": detail})

    def check_file(self, src, no, path):
        if path in self.exact:
            self.edges[src].add(path)
            if self.excluded(path):
                self.note("excluded from export", src, no, path, "matches the preset's exclude filter")
            elif self.in_pack(path) is False:
                self.note("not in the pack", src, no, path, "exists, but the native export did not store it")
            return
        alias = self.lower.get(path.lower())
        if alias:
            self.note("case alias", src, no, path, "the file is " + alias[0])
        elif Path(path).suffix:
            self.note("missing", src, no, path)

    def check_dir(self, src, no, path):
        if path in self.dirs:
            return
        alias = self.dirs_lower.get(path.lower())
        if alias:
            self.note("case alias", src, no, path + "/", "the folder is " + sorted(alias)[0] + "/")
        else:
            self.note("missing", src, no, path + "/")

    def check_dynamic(self, src, no, pattern, values):
        rx = re.compile("^" + ".*".join(re.escape(p) for p in pattern.split("*")) + "$")
        rxi = re.compile(rx.pattern, re.I)
        hits = [n for n in self.names if rx.match(n)]
        loose = [n for n in self.names if rxi.match(n) and not rx.match(n)]
        for n in hits:
            self.edges[src].add(n)
        if loose:
            self.note("case alias", src, no, pattern, f"{len(loose)} files match only without case, e.g. {loose[0]}")
        fixed = pattern.split("*")[0]
        if not hits and not loose and "/" in fixed:
            folder = fixed.rsplit("/", 1)[0]
            if folder not in self.dirs:
                self.note("missing", src, no, pattern, "no file matches and the folder does not exist")
        out = [n for n in hits if not self.excluded(n) and self.in_pack(n) is False]
        if out:
            self.note("not in the pack", src, no, pattern, f"{len(out)} of {len(hits)} matching files were not stored, e.g. {out[0]}")
        # A case-insensitive disk: every data value the game could put in the gaps (the same
        # value in each gap, as in "models/%s/%s_1k.gltf"). A value that only matches a file when
        # case is ignored loads in the editor on a Mac or Windows disk and nowhere else.
        if values and not loose and 1 <= pattern.count("*") <= 2 and "/" in fixed:
            bad = []
            for v in values:
                cand = pattern.replace("*", v)
                if cand not in self.exact and cand.lower() in self.lower:
                    bad.append((v, self.lower[cand.lower()][0]))
            if bad:
                bad.sort()
                self.note("case exposed", src, no, pattern,
                          f"a data string {bad[0][0]!r} differs only by case from {bad[0][1]}"
                          + (f" (+{len(bad) - 1} more)" if len(bad) > 1 else ""))

    def collisions(self):
        return sorted(v for v in self.lower.values() if len(v) > 1)

    # --- chains -----------------------------------------------------------------------------
    def roots(self):
        out = []
        pg = self.root / "project.godot"
        if pg.exists():
            out.append("project.godot")
        return out

    def chains(self):
        """Shortest chain of files from an entry point to each file that names a bad path."""
        prev = {r: None for r in self.roots()}
        todo = deque(prev)
        while todo:
            cur = todo.popleft()
            for nxt in sorted(self.edges.get(cur, ())):
                if nxt not in prev:
                    prev[nxt] = cur
                    todo.append(nxt)
        for f in self.findings:
            chain, cur = [], f["from"]
            if cur in prev:
                while cur is not None:
                    chain.append(cur)
                    cur = prev[cur]
            f["chain"] = chain[::-1]
            f["reachable"] = bool(chain)
        return self

    def minimal(self):
        """One entry per unresolved path: the reachable reference with the shortest chain."""
        best = {}
        for f in self.findings:
            key = (f["problem"], f["path"].lower())
            rank = (not f["reachable"], len(f["chain"]), f["from"], f["line"])
            if key not in best or rank < best[key][0]:
                best[key] = (rank, f)
        return [f for _, f in sorted(best.values(), key=lambda x: (x[1]["problem"], x[0]))]


def data_values(root, names):
    """Every string the shipped JSON data holds: ids and keys that code puts into paths."""
    out = set()

    def walk(v):
        if isinstance(v, dict):
            for k, x in v.items():
                out.add(k)
                walk(x)
        elif isinstance(v, list):
            for x in v:
                walk(x)
        elif isinstance(v, str) and 0 < len(v) < 80 and " " not in v:
            out.add(v)
            out.add(v.rsplit("/", 1)[-1])
    for n in names:
        if n.endswith(".json") and not n.startswith(("screenshots/", "tests/", ".")):
            try:
                walk(json.loads((root / n).read_text()))
            except (ValueError, OSError):
                continue
    return out


def run(root, preset="Linux", export_log=None):
    t = Trace(root, preset, export_log).scan()
    t.check(data_values(t.root, t.names)).chains()
    return t


def selftest():
    """A small tree with one of each problem planted: every one must be found, and nothing else."""
    import tempfile
    with tempfile.TemporaryDirectory() as d:
        root = Path(d)
        tree = {
            "project.godot": 'run/main_scene="res://scenes/boot.gd"\n',
            "scenes/boot.gd": 'const A := preload("res://art/Rock.png")\nconst B := preload("res://Art/rock.png")\n'
                              'const C := preload("res://game/sky.gd")\nconst D := preload("helper.gd")\n',
            "scenes/helper.gd": "extends Node\n",
            "game/sky.gd": 'func f(id):\n\treturn load("res://data/skies/%s.json" % id)\n'
                           'func g():\n\treturn load("res://data/gone.json")\n'
                           'func h(n):\n\treturn load("res://Data/skies/" + n + ".json")\n',
            "game/unused.gd": 'const X := preload("res://art/ROCK.png")\n',
            "art/Rock.png": "x", "data/skies/anvil.json": '{"name": "Anvil"}', "data/planets.json": '{"anvil": {"name": "Anvil"}}',
            "docs/Readme.md": "a", "docs/README.md": "b",
        }
        for name, text in tree.items():
            (root / name).parent.mkdir(parents=True, exist_ok=True)
            (root / name).write_text(text)
        t = run(root)
        got = {(f["problem"], f["path"], f["reachable"]) for f in t.findings}
        want = {("case alias", "Art/rock.png", True), ("case alias", "art/ROCK.png", False),
                ("missing", "data/gone.json", True), ("case alias", "Data/skies/*.json", True),
                ("case exposed", "data/skies/*.json", True)}
        ok = got == want and t.collisions() == [["docs/README.md", "docs/Readme.md"]]
        chain = next(f["chain"] for f in t.findings if f["path"] == "data/gone.json")
        ok = ok and chain == ["project.godot", "scenes/boot.gd", "game/sky.gd"]
        one = [f for f in t.minimal() if f["path"].lower() == "art/rock.png"]
        ok = ok and len(one) == 1 and one[0]["reachable"]
        print("selftest", "passed" if ok else f"FAILED\n got {sorted(got)}\n want {sorted(want)}\n {t.collisions()} {chain}")
        return 0 if ok else 1


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=str(Path(__file__).resolve().parents[3]))
    ap.add_argument("--preset", default="Linux")
    ap.add_argument("--export-log")
    ap.add_argument("--json")
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--all", action="store_true", help="every reference, not one per unresolved path")
    args = ap.parse_args()
    if args.selftest:
        return selftest()
    t = run(args.root, args.preset, args.export_log)
    rows = t.findings if args.all else t.minimal()
    kinds = defaultdict(int)
    for f in t.refs:
        kinds[f[2]] += 1
    print(f"{len(t.names)} files, {sum(kinds.values())} path references "
          f"({kinds['file']} fixed, {kinds['dynamic']} built at run time, {kinds['dir']} folders)"
          + (f", pack holds {len(t.stored)} entries" if t.stored is not None else ", no export log"))
    print(f"names that differ only by case: {len(t.collisions())}")
    count = defaultdict(lambda: [0, 0])
    for f in rows:
        count[f["problem"]][0 if f["reachable"] else 1] += 1
    for k, (a, b) in sorted(count.items()):
        print(f"  {k}: {a} reachable from the game's entry points, {b} not")
    for f in rows:
        if not f["reachable"]:
            continue
        print(f"\n[{f['problem']}] {f['path']}\n  {f['from']}:{f['line']}  {f['detail']}\n  chain: " + " > ".join(f["chain"]))
    if args.json:
        Path(args.json).write_text(json.dumps({"findings": rows, "collisions": t.collisions()}, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
