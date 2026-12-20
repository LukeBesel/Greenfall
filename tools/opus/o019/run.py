#!/usr/bin/env python3
"""O019 failure sweep (from O011's crash sweep; --mode crash keeps that behaviour): for each scenario, kill a real planet transfer before every
file mutation under the save folder, then Continue in a fresh process and finish
the trip ("settle"). Compares each ledger with the uncrashed reference.

Usage: python3 -I tools/opus/o011/run.py --godot godot --shim /path/crashfs.so \
           --work /tmp/o011 [--scn A,B,C]
Build the shim first: gcc -shared -fPIC -O2 -o crashfs.so tools/opus/o011/crashfs.c -ldl
"""
import argparse, json, os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
REL = "godot/app_userdata/Greenfall/saves_o011_round"


def godot(a, work, phase_args, crash=0, log=None, tear="", fail=None):
    env = dict(os.environ)
    for k in ("XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME"):
        env[k] = os.path.join(work, k.split("_")[1].lower())
        os.makedirs(env[k], exist_ok=True)
    if crash is not None:
        env["LD_PRELOAD"] = a.shim
        env["O011_ROOT"] = os.path.join(work, "data", REL)
        env["O011_CRASH_AT"] = str(crash)
        env["O011_TEAR"] = tear
        if fail:
            env["O011_FAIL_FROM"] = str(fail[0])
            env["O011_FAIL"] = fail[1]
            env["O011_CRASH_AT"] = "0"
        if log:
            env["O011_LOG"] = log
    cmd = [a.godot, "--headless", "--path", REPO, "-s", "res://tools/opus/o019/xfer.gd", "--",
           "--save-dir=o011"] + phase_args
    p = subprocess.run(cmd, env=env, capture_output=True, text=True, timeout=600)
    return p.returncode, p.stdout + p.stderr


def files(work):
    root = os.path.join(work, "data", REL, "p1")
    return sorted(os.listdir(root)) if os.path.isdir(root) else []


def ledger(path):
    try:
        return json.load(open(path))
    except Exception:
        return None


KEYS = ["planet", "slot", "cubes", "parts", "carry", "kit_robots", "lift", "rocket_tier", "current",
        "worlds", "travel_upgrades", "profile_rocket_tier"]


def project(led):
    if led is None:
        return None
    out = {k: led.get(k) for k in KEYS}
    out["slots"] = {s: (None if v is None else {k: v[k] for k in ("cubes", "parts", "crew")})
                    for s, v in (led.get("slots") or {}).items()}
    return out


def diff(a, b, pre=""):
    out = []
    if isinstance(a, dict) and isinstance(b, dict):
        for k in sorted(set(a) | set(b)):
            out += diff(a.get(k), b.get(k), pre + "." + str(k))
    elif isinstance(a, float) or isinstance(b, float):
        if a is None or b is None or abs(float(a) - float(b)) > 1e-6:
            out.append("%s: %r != %r" % (pre, a, b))
    elif a != b:
        out.append("%s: %r != %r" % (pre, a, b))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", default="godot")
    ap.add_argument("--shim", required=True)
    ap.add_argument("--work", required=True)
    ap.add_argument("--scn", default="A,B,C")
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--mode", default="fail", choices=["fail", "crash"])
    a = ap.parse_args()
    report = {}
    for scn in a.scn.split(","):
        base = os.path.join(a.work, scn, "seed")
        shutil.rmtree(os.path.join(a.work, scn), ignore_errors=True)
        rc, out = godot(a, base, ["--o011-phase=seed", "--o011-scn=" + scn], crash=None)
        assert rc == 0, out[-2000:]
        # Reference: no crash.
        ref = os.path.join(a.work, scn, "ref")
        shutil.copytree(base, ref)
        log = os.path.join(a.work, scn, "ops.txt")
        rc, out = godot(a, ref, ["--o011-phase=xfer", "--o011-scn=" + scn], crash=0, log=log)
        assert rc == 0, out[-2000:]
        ops = [l.rstrip("\n").split("\t") for l in open(log)]
        rc, _ = godot(a, ref, ["--o011-phase=continue", "--o011-out=" + os.path.join(ref, "cont.json")], crash=None)
        ref_cont = ledger(os.path.join(ref, "cont.json"))
        rc, _ = godot(a, ref, ["--o011-phase=settle", "--o011-scn=" + scn, "--o011-out=" + os.path.join(ref, "settle.json")], crash=None)
        ref_settle = project(ledger(os.path.join(ref, "settle.json")))
        rows = []
        if a.mode == "crash":
            cases = [(n, "") for n in range(1, len(ops) + 1)]
            cases += [(n, t) for n in range(1, len(ops) + 1) if ops[n - 1][1] == "close-write" for t in ("half", "zero")]
        else:
            cases = [(n, k) for n in range(1, len(ops) + 1) for k in ("enospc", "eacces")
                     if (k == "enospc") == (ops[n - 1][1] == "close-write")]
        def one(case):
            n, tear = case
            run = os.path.join(a.work, scn, "c%02d%s" % (n, tear))
            shutil.copytree(base, run)
            if a.mode == "crash":
                rc, out = godot(a, run, ["--o011-phase=xfer", "--o011-scn=" + scn], crash=n, tear=tear)
            else:
                rc, out = godot(a, run, ["--o011-phase=xfer", "--o011-scn=" + scn], crash=0, fail=(n, tear),
                                log=os.path.join(run, "ops.txt"))
            on_disk = files(run)
            rc_c, _ = godot(a, run, ["--o011-phase=continue", "--o011-out=" + os.path.join(run, "cont.json")], crash=None)
            cont = ledger(os.path.join(run, "cont.json"))
            rc_s, out_s = godot(a, run, ["--o011-phase=settle", "--o011-scn=" + scn, "--o011-out=" + os.path.join(run, "settle.json")], crash=None)
            settle = project(ledger(os.path.join(run, "settle.json")))
            d = diff(ref_settle, settle)
            notes = [l for l in out.splitlines() if "[o019]" in l or "ERROR" in l or "WARNING" in l][:12]
            row = {"n": n, "tear": tear, "notes": notes, "op": ops[n - 1][1], "path": os.path.basename(ops[n - 1][2]), "xfer_rc": rc,
                   "files": on_disk, "continue_rc": rc_c,
                   "continue": None if cont is None else {k: cont.get(k) for k in ("planet", "slot", "cubes", "parts", "carry", "current")},
                   "settle_rc": rc_s, "settle_diff": d}
            print("%s c%02d%-4s %-12s %-22s cont=%s settle_diff=%d" % (scn, n, tear, row["op"], row["path"], row["continue"], len(d)), flush=True)
            for x in d:
                print("      ", x)
            return row
        with ThreadPoolExecutor(a.jobs) as ex:
            rows = list(ex.map(one, cases))
        report[scn] = {"ops": ops, "reference_continue": ref_cont, "reference_settle": ref_settle, "rows": rows}
    out = os.path.join(a.work, "o019_report.json")
    json.dump(report, open(out, "w"), indent=1)
    print("report", out)


if __name__ == "__main__":
    main()
