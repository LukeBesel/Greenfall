#!/usr/bin/env python3
"""F168: terrain, junk and reward ids under shuffled folder listings and a decimal comma.

Runs the real game several times (tools/fable/f168/run_ids.gd) and compares the digests:

  base A, base B          identical runs: ids that differ here are timing noise and are set aside
  shuffle 1, shuffle 2    every folder listing in a seeded random order (perturb.c)
  system de_DE            the system locale set to German the ordinary way (LC_ALL), no forcing
  comma                   the process's number locale forced to de_DE (decimal comma), as a
                          library calling setlocale(LC_ALL, "") inside the game would do
  shuffle + comma

  python3 tools/fable/f168/compare.py --work /tmp/f168 [--godot godot] [--keep]

Needs gcc and localedef (for the shim and a private de_DE locale); writes only under --work and
an isolated save folder per run.
"""
import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
RUNS = [("base A", {}), ("base B", {}), ("shuffle 1", {"F168_SHUFFLE": "1"}), ("shuffle 2", {"F168_SHUFFLE": "2"}),
        ("system de_DE", {"LC_ALL": "de_DE.UTF-8", "LANG": "de_DE.UTF-8"}),
        ("comma", {"F168_NUMERIC": "de_DE.UTF-8"}), ("shuffle + comma", {"F168_SHUFFLE": "3", "F168_NUMERIC": "de_DE.UTF-8"})]


def prepare(work):
    work.mkdir(parents=True, exist_ok=True)
    so = work / "perturb.so"
    subprocess.run(["gcc", "-shared", "-fPIC", "-O2", "-o", str(so), str(HERE / "perturb.c"), "-ldl"], check=True)
    loc = work / "locale"
    loc.mkdir(exist_ok=True)
    if not (loc / "de_DE.UTF-8").exists():
        subprocess.run(["localedef", "-i", "de_DE", "-f", "UTF-8", str(loc / "de_DE.UTF-8")], check=False)
    return so, loc


def run(godot, work, so, loc, i, extra):
    out = work / f"ids_{i}.json"
    if out.exists():
        out.unlink()
    env = dict(os.environ, LD_PRELOAD=str(so), LOCPATH=str(loc), **extra)
    cmd = [godot, "--headless", "--fixed-fps", "30", "--path", str(ROOT), "-s", "tools/fable/f168/run_ids.gd", "--",
           "--fresh", "--orbit", "--no-intro", f"--save-dir=f168ids{i}", f"--f168-out={out}"]
    log = open(work / f"run_{i}.log", "w")
    subprocess.run(cmd, env=env, stdout=log, stderr=subprocess.STDOUT, timeout=900)
    return json.loads(out.read_text())


def compare(digests):
    names = [n for n, _ in RUNS]
    a, b = digests[0], digests[1]
    shared = set(a) & set(b)
    noisy = {k for k in shared if a[k] != b[k]}
    stable = shared - noisy
    rows = []
    for name, d in zip(names[2:], digests[2:]):
        both = stable & set(d)
        changed = sorted(k for k in both if d[k] != a[k])
        rows.append((name, len(both), changed))
    return stable, noisy, rows


def groups(keys):
    out = {}
    for k in keys:
        g = k.split(".")[0] if not k.startswith("junk.cell.") else "junk cells"
        out[g] = out.get(g, 0) + 1
    return ", ".join(f"{g} {n}" for g, n in sorted(out.items()))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--work", required=True)
    ap.add_argument("--godot", default="godot")
    ap.add_argument("--reuse", action="store_true", help="compare the digests already in --work")
    args = ap.parse_args()
    work = Path(args.work)
    if args.reuse:
        digests = [json.loads((work / f"ids_{i}.json").read_text()) for i in range(len(RUNS))]
    else:
        so, loc = prepare(work)
        digests = [run(args.godot, work, so, loc, i, extra) for i, (_, extra) in enumerate(RUNS)]
    stable, noisy, rows = compare(digests)
    print(f"ids in a run: {len(digests[0])}; the same in both base runs: {len(stable)} ({groups(stable)})")
    print(f"set aside as timing noise: {len(noisy)} ({groups(noisy)})")
    bad = 0
    for name, n, changed in rows:
        print(f"{name:16} {n} ids compared, {len(changed)} changed")
        for k in changed[:12]:
            print(f"    {k}: {json.dumps(digests[0][k])[:70]} -> {json.dumps(digests[[x for x, _ in RUNS].index(name)][k])[:70]}")
        bad += len(changed)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
