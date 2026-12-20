#!/usr/bin/env python3
"""[O236] Apply the save-fix diffs in every legal order and compare the results.

Text level only: each order starts from the base blobs of the touched files in a
throwaway git repo, applies the patches one by one with `git apply` (as Codex
would), and records failures plus the sha256 of every touched file at the end.
O125 is stacked on O012 part 1, so orders that put it first are illegal and are
counted separately (they must fail).

usage: python3 -I order_sweep.py <repo at base> <patch dir> [--out result.json]
"""
import hashlib, itertools, json, os, shutil, subprocess, sys, tempfile

DEPENDS = {"O125onO012p1": "O012p1"}


def run(cmd, cwd):
    return subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)


def touched(patches):
    files = set()
    for p in patches.values():
        for line in open(p):
            if line.startswith("+++ b/"):
                files.add(line[6:].strip())
    return sorted(files)


def main():
    repo, pdir = sys.argv[1], sys.argv[2]
    out = sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else None
    patches = {f[:-5]: os.path.abspath(os.path.join(pdir, f)) for f in sorted(os.listdir(pdir)) if f.endswith(".diff")}
    files = touched(patches)
    base = tempfile.mkdtemp(prefix="o236_base_")
    for f in files:
        os.makedirs(os.path.dirname(os.path.join(base, f)), exist_ok=True)
        blob = subprocess.run(["git", "show", "6762a03497ed4ea6f291029ba11f03225b569f63:" + f], cwd=repo, capture_output=True).stdout
        open(os.path.join(base, f), "wb").write(blob)
    run(["git", "init", "-q"], base)
    names = sorted(patches)
    legal, illegal_ok, results = 0, 0, {}
    finals = {}
    fails = []
    for order in itertools.permutations(names):
        pos = {n: i for i, n in enumerate(order)}
        is_legal = all(pos[k] > pos[v] for k, v in DEPENDS.items() if k in pos and v in pos)
        work = tempfile.mkdtemp(prefix="o236_w_")
        shutil.copytree(base, work, dirs_exist_ok=True)
        failed = None
        for n in order:
            r = run(["git", "apply", "--whitespace=nowarn", patches[n]], work)
            if r.returncode != 0:
                failed = (n, r.stderr.strip().splitlines()[:2])
                break
        if is_legal:
            legal += 1
            if failed:
                fails.append({"order": order, "failed": failed})
            else:
                h = hashlib.sha256()
                for f in files:
                    h.update(f.encode() + b"\0" + open(os.path.join(work, f), "rb").read())
                finals.setdefault(h.hexdigest(), []).append(order)
        elif failed and failed[0] in DEPENDS:
            illegal_ok += 1
        else:
            fails.append({"order": order, "failed": failed, "illegal_but_applied": True})
        shutil.rmtree(work)
    res = {"patches": names, "files": files, "legal_orders": legal, "illegal_orders_refused": illegal_ok,
           "distinct_final_trees": len(finals), "final_tree_sha256": list(finals.keys()),
           "orders_per_tree": [len(v) for v in finals.values()], "failures": fails}
    shutil.rmtree(base)
    txt = json.dumps(res, indent=1)
    print(txt if len(txt) < 4000 else txt[:4000])
    if out:
        open(out, "w").write(txt)


if __name__ == "__main__":
    main()
