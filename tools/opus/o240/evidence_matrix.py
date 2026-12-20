#!/usr/bin/env python3
"""O240: index Opus evidence per world and campaign stage from git (no checkout).

usage: python3 -I evidence_matrix.py REPO BASE_SHA [--remote origin]
Reads every refs/remotes/<remote>/opus/* branch (fetch them first:
  git fetch --depth 1 origin 'refs/heads/opus/*:refs/remotes/origin/opus/*'),
takes the files each branch adds under docs/opus, tests, tools/opus, systems/opus relative to BASE,
and classifies each report by world (name in the report) x stage (keyword in the same paragraph)
x evidence kind (fixture test / real-game probe). Also counts base tests/ and tools/ per world.
Coarse by design (keyword match): the curated matrix in docs/opus/O240.md is the source of truth.
"""
import re, subprocess, sys
from collections import defaultdict

WORLDS = ["Verdance", "Ochre", "Tidewell", "Rime", "Anvil"]
STAGES = {
    "arrive": r"first landing|arriv|touchdown|landed on",
    "local": r"card|objective|hub repair|wake|pad repair",
    "gate": r"exit gate|leave_pct|departure|launch_blocker|threshold|exit beat",
    "save": r"reload|Continue|round trip|save",
    "return": r"\breturn",
    "restore": r"100%|restored|clearance|last cell|final pile|remaining",
    "ending": r"Mk VII|Homecoming|ending|credits",
}
REAL = r"real game|scripted play|boots? `?scenes/boot|_probe\.gd|probe\.gd|--orbit"


def git(repo, *a):
    return subprocess.run(["git", "-C", repo, *a], capture_output=True, text=True).stdout


def main():
    repo, base = sys.argv[1], sys.argv[2]
    remote = sys.argv[sys.argv.index("--remote") + 1] if "--remote" in sys.argv else "origin"
    refs = [r for r in git(repo, "for-each-ref", "--format=%(refname:short)", f"refs/remotes/{remote}/opus/").split() if "status" not in r]
    cell = defaultdict(lambda: {"fixture": set(), "real": set()})
    states = {}
    for r in refs:
        oid = r.split("/")[-1].split("-")[0]
        files = git(repo, "diff", "--name-only", base, r, "--", "docs/opus", "tests", "tools/opus", "systems/opus").split()
        md = git(repo, "show", f"{r}:docs/opus/{oid}.md") if f"docs/opus/{oid}.md" in files else ""
        m = re.search(r"[Ss]tate[^:\n]*:\s*\**([A-Za-z\-]+)", md)
        states[oid] = m.group(1) if m else "?"
        has_test = any(f.startswith("tests/") and f.endswith(".gd") for f in files)
        has_tool = any(f.startswith("tools/opus") and f.endswith(".gd") for f in files)
        for para in re.split(r"\n\s*\n", md):
            real_para = has_tool and re.search(REAL, para, re.I)
            for w in WORLDS:
                if not re.search(w, para, re.I):
                    continue
                for s, rx in STAGES.items():
                    if re.search(rx, para, re.I):
                        if has_test:
                            cell[(w, s)]["fixture"].add(oid)
                        if real_para:
                            cell[(w, s)]["real"].add(oid)
    print("stage | " + " | ".join(WORLDS))
    for s in STAGES:
        row = []
        for w in WORLDS:
            c = cell[(w, s)]
            row.append(f"F{len(c['fixture'])}/R{len(c['real'])}")
        print(f"{s} | " + " | ".join(row))
    print()
    for s in STAGES:
        for w in WORLDS:
            c = cell[(w, s)]
            print(f"{w}.{s} real: {' '.join(sorted(c['real']))}")
    print()
    kinds = defaultdict(int)
    for v in states.values():
        kinds[v] += 1
    print("report states:", dict(sorted(kinds.items(), key=lambda kv: -kv[1])))
    base_tests = git(repo, "ls-tree", "-r", "--name-only", base, "tests/").split()
    print("base test suites:", sum(1 for t in base_tests if t.endswith(".gd")))
    for w in WORLDS:
        n = 0
        for t in base_tests:
            if t.endswith(".gd") and re.search(w, git(repo, "show", f"{base}:{t}"), re.I):
                n += 1
        print(f"base suites naming {w}: {n}")


if __name__ == "__main__":
    main()
