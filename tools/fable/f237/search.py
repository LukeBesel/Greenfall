#!/usr/bin/env python3
"""[F237] Random valid sequences on the loaded game, and a shrinker for the first failure.

  GODOT=/path/to/godot python3 tools/fable/f237/search.py --runs 12 --length 14 --jobs 4 --seed 237 --out /tmp/f237
  GODOT=/path/to/godot python3 tools/fable/f237/search.py --replay P,B,W,K,R --out /tmp/f237
  GODOT=/path/to/godot python3 tools/fable/f237/search.py --shrink B,T,P,W,K,O,K,K,R --out /tmp/f237

Each run boots a new game in a throwaway data folder (about 70 s) and plays one sequence with
tools/fable/f237/seq_run.gd. A sequence fails when the runner reports a violation. Shrinking is
delta debugging: drop chunks of operations while the same kind of violation still appears.
"""
import argparse, concurrent.futures, json, os, random, subprocess, sys, tempfile

OPS = {"P": 3, "U": 2, "B": 4, "W": 4, "R": 4, "K": 2, "F": 2, "X": 1, "C": 1, "S": 3, "O": 2, "Q": 1, "G": 2, "T": 1}
HEAVY = {"X": 2, "C": 2, "F": 4}  # at most this many per sequence (each costs 20 to 60 s)
ROOT = os.path.dirname(os.path.abspath(__file__)) + "/../../.."


def make(rng, length):
    seq, used = [], {}
    names, weights = list(OPS), list(OPS.values())
    while len(seq) < length:
        op = rng.choices(names, weights)[0]
        if op in HEAVY and used.get(op, 0) >= HEAVY[op]:
            continue
        used[op] = used.get(op, 0) + 1
        seq.append(op)
    return seq


def run(seq, out_dir, tag):
    data = tempfile.mkdtemp()
    out = os.path.join(out_dir, tag + ".json")
    if os.path.exists(out):
        os.remove(out)
    cmd = [os.environ.get("GODOT", "godot"), "--headless", "--path", ROOT, "-s", "tools/fable/f237/seq_probe.gd", "--",
           "--fresh", "--orbit", "--no-intro", "--save-dir=f237" + tag, "--f237-ops=" + ",".join(seq), "--f237-out=" + out]
    with open(os.path.join(out_dir, tag + ".log"), "w") as log:
        try:
            subprocess.run(cmd, stdout=log, stderr=subprocess.STDOUT, timeout=900, env=dict(os.environ, XDG_DATA_HOME=data))
        except subprocess.TimeoutExpired:
            return {"violations": [{"at": -1, "op": "?", "what": "timed out"}], "log": []}
    try:
        return json.load(open(out))
    except Exception:
        return {"violations": [{"at": -1, "op": "?", "what": "no result written (crash)"}], "log": []}


def kind(res):
    v = res.get("violations", [])
    return v[0]["what"].split("(")[0].split(":")[0][:40] if v else ""


def shrink(seq, out_dir, want):
    n, step = 2, 0
    while len(seq) >= 2:
        size = max(1, len(seq) // n)
        cut = False
        for i in range(0, len(seq), size):
            trial = seq[:i] + seq[i + size:]
            if not trial:
                continue
            step += 1
            res = run(trial, out_dir, "shrink%d" % step)
            print("  try %s: %s" % (",".join(trial), kind(res) or "passes"), flush=True)
            if kind(res) == want:
                seq, n, cut = trial, max(n - 1, 2), True
                break
        if not cut:
            if size == 1:
                break
            n = min(len(seq), n * 2)
    return seq


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--runs", type=int, default=8)
    ap.add_argument("--length", type=int, default=14)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--seed", type=int, default=237)
    ap.add_argument("--out", default=tempfile.mkdtemp())
    ap.add_argument("--replay")
    ap.add_argument("--shrink")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    if a.replay or a.shrink:
        seq = (a.replay or a.shrink).split(",")
        res = run(seq, a.out, "replay")
        print(",".join(seq), "->", json.dumps(res.get("violations", [])), flush=True)
        if a.shrink and kind(res):
            small = shrink(seq, a.out, kind(res))
            print("smallest:", ",".join(small))
        return 1 if res.get("violations") else 0
    rng = random.Random(a.seed)
    seqs = [make(rng, a.length) for _ in range(a.runs)]
    failed = None
    with concurrent.futures.ThreadPoolExecutor(a.jobs) as pool:
        for i, res in enumerate(pool.map(lambda p: run(p[1], a.out, "run%d" % p[0]), enumerate(seqs))):
            applied = sum(1 for l in res.get("log", []) if " ok" in l or "refused" in l or "returned" in l)
            print("%2d %s | %d of %d applied | %d violations %s" % (i, ",".join(seqs[i]), applied, len(seqs[i]), len(res.get("violations", [])), kind(res)), flush=True)
            if res.get("violations") and failed is None:
                failed = (seqs[i], res)
    if failed is None:
        print("no violation in %d sequences" % len(seqs))
        return 0
    print("first failure:", ",".join(failed[0]), json.dumps(failed[1]["violations"][:3]))
    small = shrink(failed[0], a.out, kind(failed[1]))
    print("smallest:", ",".join(small))
    return 1


if __name__ == "__main__":
    sys.exit(main())
