#!/usr/bin/env python3
"""O128: kill the return flight Ochre -> Verdance before every file mutation (and tear every
write), while Verdance's 600 s of away crew pay settles, then Continue / finish / Continue again.
The crew stand-in pays 1 cube per away second, so Verdance's cubes say how many away seconds
were paid. Expected after every case: exactly 600 paid once (cubes 1600, remote_cubes 600),
no claim left open, Ochre untouched (4050).

  gcc -shared -fPIC -O2 -o /tmp/crashfs.so tools/opus/o126/crashfs.c -ldl
  python3 -I tools/opus/o128/run.py --shim /tmp/crashfs.so --work /tmp/o128
Shim and driver pattern from tools/opus/o011 (O011 worker).
"""
import argparse, json, os, shutil, subprocess
from concurrent.futures import ThreadPoolExecutor

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
REL = "godot/app_userdata/Greenfall/saves_o128_round"


def godot(a, work, args, crash=None, log=None, tear=""):
    env = dict(os.environ)
    for k in ("XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME"):
        env[k] = os.path.join(work, k.split("_")[1].lower())
        os.makedirs(env[k], exist_ok=True)
    if crash is not None:
        env["LD_PRELOAD"] = a.shim
        env["O011_ROOT"] = os.path.join(work, "data", REL)
        env["O011_CRASH_AT"] = str(crash)
        env["O011_TEAR"] = tear
        if log:
            env["O011_LOG"] = log
    cmd = [a.godot, "--headless", "--path", a.repo, "-s", "res://tools/opus/o128/xfer.gd", "--", "--save-dir=o128"] + args
    p = subprocess.run(cmd, env=env, capture_output=True, text=True, timeout=600)
    return p.returncode, p.stdout + p.stderr


def ledger(path):
    try:
        return json.load(open(path))
    except Exception:
        return None


def paid_lines(out):
    return [float(l.split()[-1]) for l in out.splitlines() if l.startswith("[o128] arrive paid")]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", default="godot")
    ap.add_argument("--repo", default=REPO)
    ap.add_argument("--shim", required=True)
    ap.add_argument("--work", required=True)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--rename", default="Renamed")
    a = ap.parse_args()
    shutil.rmtree(a.work, ignore_errors=True)
    seed = os.path.join(a.work, "seed")
    rc, out = godot(a, seed, ["--o128-phase=seed"])
    assert rc == 0, out[-3000:]
    ref = os.path.join(a.work, "ref")
    shutil.copytree(seed, ref)
    log = os.path.join(a.work, "ops.txt")
    rc, out = godot(a, ref, ["--o128-phase=xfer", "--o128-rename=" + a.rename], crash=0, log=log)
    assert rc == 0, out[-3000:]
    godot(a, ref, ["--o128-phase=settle", "--o128-out=" + os.path.join(ref, "settle.json")])
    want = ledger(os.path.join(ref, "settle.json"))
    ops = [l.rstrip("\n").split("\t") for l in open(log)]
    cases = [(n, "") for n in range(1, len(ops) + 1)]
    cases += [(n, t) for n in range(1, len(ops) + 1) if ops[n - 1][1] == "close-write" for t in ("half", "zero")]

    def one(case):
        n, tear = case
        run = os.path.join(a.work, "c%02d%s" % (n, tear))
        shutil.copytree(seed, run)
        rc_x, out_x = godot(a, run, ["--o128-phase=xfer", "--o128-rename=" + a.rename], crash=n, tear=tear)
        rc_c, out_c = godot(a, run, ["--o128-phase=continue", "--o128-out=" + os.path.join(run, "cont.json")])
        rc_s, out_s = godot(a, run, ["--o128-phase=settle", "--o128-out=" + os.path.join(run, "settle.json")])
        got = ledger(os.path.join(run, "settle.json")) or {}
        cont = ledger(os.path.join(run, "cont.json")) or {}
        problems = []
        for k in ("planet", "cubes", "remote_cubes"):
            if got.get(k) != want.get(k):
                problems.append("%s %r != %r" % (k, got.get(k), want.get(k)))
        for s in ("0", "1"):
            g = (got.get("slots") or {}).get(s)
            w = (want.get("slots") or {}).get(s)
            if (g or {}).get("cubes") != (w or {}).get("cubes"):
                problems.append("slot %s cubes %r != %r" % (s, (g or {}).get("cubes"), (w or {}).get("cubes")))
        names = (cont.get("name"), got.get("name"))
        if got.get("name") not in ("", a.rename) and got.get("name") != want.get("name"):
            problems.append("name %r" % (got.get("name"),))
        if len(got.get("worlds", [])) != len(want.get("worlds", [])):
            problems.append("worlds %d != %d" % (len(got.get("worlds", [])), len(want.get("worlds", []))))
        open_claims = [w for w in got.get("worlds", []) if w.get("claim")]
        pays = paid_lines(out_x) + paid_lines(out_c) + paid_lines(out_s)
        row = {"n": n, "tear": tear, "op": ops[n - 1][1], "path": os.path.basename(ops[n - 1][2]),
               "rc": [rc_x, rc_c, rc_s], "cont_planet": cont.get("planet"), "cont_cubes": cont.get("cubes"),
               "pays_seen": pays, "final": {k: got.get(k) for k in ("planet", "cubes", "remote_cubes", "claim_id")},
               "open_claims": open_claims, "names": names, "problems": problems}
        print("c%02d%-4s %-11s %-20s cont=(%s, %s) pays=%s final=%s claims=%d names=%s problems=%s" % (
            n, tear, row["op"], row["path"], row["cont_planet"], row["cont_cubes"], pays, row["final"], len(open_claims), names, problems), flush=True)
        return row

    with ThreadPoolExecutor(a.jobs) as ex:
        rows = list(ex.map(one, cases))
    rep = {"ops": ops, "reference": want, "rows": rows}
    json.dump(rep, open(os.path.join(a.work, "o128_report.json"), "w"), indent=1)
    print("cases %d, with problems %d" % (len(rows), sum(1 for r in rows if r["problems"])))


if __name__ == "__main__":
    main()
