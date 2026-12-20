#!/usr/bin/env python3
"""O126: chain two interrupted arrivals with one preexisting broken archive.

Each case: seed (Verdance pad save, plus <slot>.save.broken planted as an earlier damaged file);
flight 1 Verdance -> Ochre killed before mutation N1 (optionally torn); a fresh Continue; flight 2
(the same trip again if flight 1 rolled back, else the return trip) killed before mutation N2;
then "final": Continue and finish flight 2. The ledger is compared with the uncrashed chain
that ends on the same planet, and the planted archive's SHA-256 is followed through every step.
Shim and driver pattern from tools/opus/o011 (O011 worker).

  gcc -shared -fPIC -O2 -o /tmp/crashfs.so tools/opus/o126/crashfs.c -ldl
  python3 -I tools/opus/o126/run.py --shim /tmp/crashfs.so --work /tmp/o126 --archive 0,1,none
"""
import argparse, json, os, shutil, subprocess
from concurrent.futures import ThreadPoolExecutor

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
REL = "godot/app_userdata/Greenfall/saves_o126_round"
KEYS = ["planet", "slot", "cubes", "parts", "carry", "kit_robots", "lift", "rocket_tier", "current",
        "worlds", "travel_upgrades", "profile_rocket_tier"]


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
    cmd = [a.godot, "--headless", "--path", a.repo, "-s", "res://tools/opus/o126/xfer.gd", "--", "--save-dir=o126"] + args
    p = subprocess.run(cmd, env=env, capture_output=True, text=True, timeout=600)
    return p.returncode, p.stdout + p.stderr


def ledger(path):
    try:
        return json.load(open(path))
    except Exception:
        return None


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


def ops_of(log):
    return [l.rstrip("\n").split("\t") for l in open(log)] if os.path.exists(log) else []


def cases_for(ops, tears):
    out = [(n, "") for n in range(1, len(ops) + 1)]
    if tears:
        out += [(n, t) for n in range(1, len(ops) + 1) if ops[n - 1][1] == "close-write" for t in ("half", "zero")]
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", default="godot")
    ap.add_argument("--repo", default=REPO)
    ap.add_argument("--shim", required=True)
    ap.add_argument("--work", required=True)
    ap.add_argument("--archive", default="0,1,none")
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--tears2", action="store_true", help="also tear every close-write of flight 2")
    ap.add_argument("--probe-only", default="", help="archives (comma list) that run stage 1 only")
    ap.add_argument("--only-n1", default="", help="stage 2 only for these flight-1 cuts, e.g. 6half,6zero")
    ap.add_argument("--resume-log", default="", help="skip stage-2 chains already printed in this log")
    ap.add_argument("--keep", action="store_true", help="keep earlier archive folders (resume)")
    a = ap.parse_args()
    report = {}
    for arch in a.archive.split(","):
        top = os.path.join(a.work, "arch_" + arch)
        if not a.keep:
            shutil.rmtree(top, ignore_errors=True)
        for d in ("seed", "ref1", "ref2"):
            shutil.rmtree(os.path.join(top, d), ignore_errors=True)
        seed = os.path.join(top, "seed")
        rc, out = godot(a, seed, ["--o126-phase=seed", "--o126-scn=A", "--o126-archive-slot=" + ("-1" if arch == "none" else arch)])
        assert rc == 0, out[-3000:]
        # Uncrashed references: chain ending on Ochre (flight 1 only) and on Verdance (1 then return).
        refs = {}
        r1 = os.path.join(top, "ref1")
        shutil.copytree(seed, r1)
        log1 = os.path.join(top, "ops1.txt")
        if os.path.exists(log1):
            os.remove(log1)  # the shim appends
        rc, out = godot(a, r1, ["--o126-phase=xfer", "--o126-scn=A"], crash=0, log=log1)
        assert rc == 0, out[-3000:]
        godot(a, r1, ["--o126-phase=final", "--o126-final=1", "--o126-out=" + os.path.join(r1, "final.json")])
        refs[1] = ledger(os.path.join(r1, "final.json"))
        r2 = os.path.join(top, "ref2")
        shutil.copytree(seed, r2)
        godot(a, r2, ["--o126-phase=xfer", "--o126-scn=A"])
        rc, out = godot(a, r2, ["--o126-phase=trip2"])
        assert rc == 0, out[-3000:]
        godot(a, r2, ["--o126-phase=final", "--o126-final=0", "--o126-out=" + os.path.join(r2, "final.json")])
        refs[0] = ledger(os.path.join(r2, "final.json"))
        ops1 = ops_of(log1)
        arch_name = None if arch == "none" else "slot_%s.save.broken" % arch
        arch_sha = (ledger(os.path.join(r1, "final.json")) or {}).get("files", {}).get(arch_name) if arch_name else None
        seed_files = None

        def one_chain(n1, t1, n2, t2, run):
            rc1, _ = godot(a, run, ["--o126-phase=xfer", "--o126-scn=A"], crash=n1, tear=t1)
            rc_c, _ = godot(a, run, ["--o126-phase=continue", "--o126-out=" + os.path.join(run, "cont1.json")])
            c1 = ledger(os.path.join(run, "cont1.json")) or {}
            fin = 0 if c1.get("planet") == 1 else 1
            log2 = os.path.join(run, "ops2.txt")
            rc2, _ = godot(a, run, ["--o126-phase=trip2", "--o126-out=" + os.path.join(run, "trip2.json")], crash=n2, tear=t2, log=log2)
            rc_f, _ = godot(a, run, ["--o126-phase=final", "--o126-final=%d" % fin, "--o126-out=" + os.path.join(run, "final.json")])
            f = ledger(os.path.join(run, "final.json"))
            d = diff(project(refs[fin]), project(f))
            files = (f or {}).get("files", {})
            kept = None if not arch_name else files.get(arch_name) == arch_sha
            return {"n1": n1, "t1": t1, "n2": n2, "t2": t2, "rc": [rc1, rc_c, rc2, rc_f], "c1_planet": c1.get("planet"),
                    "final_planet": fin, "diff": d, "archive_kept": kept, "files": sorted(files),
                    "ops2": len(ops_of(log2))}

        # Stage 1: every flight-1 cut (with tears), flight 2 uncrashed, to learn each chain's flight-2 ops.
        stage1 = {}
        def s1(case):
            n1, t1 = case
            run = os.path.join(top, "c%02d%s_probe" % (n1, t1))
            shutil.rmtree(run, ignore_errors=True)
            shutil.copytree(seed, run)
            row = one_chain(n1, t1, 0, "", run)
            stage1[(n1, t1)] = row
            return row
        with ThreadPoolExecutor(a.jobs) as ex:
            probe = list(ex.map(s1, cases_for(ops1, True)))
        # Stage 2: for every flight-1 cut, cut flight 2 before each of its mutations.
        work = []
        only = set(x for x in a.only_n1.split(",") if x)
        if arch in a.probe_only.split(","):
            probe_rows = []
        else:
            probe_rows = [r for r in probe if not only or "%d%s" % (r["n1"], r["t1"]) in only]
        for row in probe_rows:
            for n2 in range(1, row["ops2"] + 1):
                work.append((row["n1"], row["t1"], n2, ""))
        if a.tears2:
            for row in probe_rows:
                log2 = os.path.join(top, "c%02d%s_probe" % (row["n1"], row["t1"]), "ops2.txt")
                for n2, t2 in cases_for(ops_of(log2), True):
                    if t2:
                        work.append((row["n1"], row["t1"], n2, t2))
        done = set()
        if a.resume_log and os.path.exists(a.resume_log):
            import re
            for l in open(a.resume_log):
                m = re.match(r"arch=(\S+) c(\d+)(\S*)\s*/(\d+)(\S*)\s", l)
                if m and m.group(1) == arch:
                    done.add((int(m.group(2)), m.group(3), int(m.group(4)), m.group(5)))
        work = [w for w in work if w not in done]
        print("arch=%s: %d chains left (%d already logged)" % (arch, len(work), len(done)), flush=True)
        def s2(c):
            n1, t1, n2, t2 = c
            run = os.path.join(top, "c%02d%s_%02d%s" % (n1, t1, n2, t2))
            shutil.rmtree(run, ignore_errors=True)
            shutil.copytree(seed, run)
            r = one_chain(n1, t1, n2, t2, run)
            print("arch=%s c%02d%-4s/%02d%-4s c1=%s fin=%s diff=%d archive_kept=%s" % (arch, n1, t1, n2, t2, r["c1_planet"], r["final_planet"], len(r["diff"]), r["archive_kept"]), flush=True)
            for x in r["diff"]:
                print("     ", x)
            shutil.rmtree(run, ignore_errors=True)
            return r
        with ThreadPoolExecutor(a.jobs) as ex:
            rows = list(ex.map(s2, work))
        for r in probe:
            print("probe arch=%s c%02d%-4s c1=%s fin=%s diff=%d archive_kept=%s files=%s" % (arch, r["n1"], r["t1"], r["c1_planet"], r["final_planet"], len(r["diff"]), r["archive_kept"], ",".join(r["files"])), flush=True)
            for x in r["diff"]:
                print("     ", x)
        report[arch] = {"ops1": ops1, "refs": refs, "probe": probe, "rows": rows}
        print("arch=%s: %d chains, %d with a ledger diff, archive lost in %d" % (arch, len(rows),
              sum(1 for r in rows if r["diff"]), sum(1 for r in rows if r["archive_kept"] is False)), flush=True)
    out = os.path.join(a.work, "o126_report.json")
    json.dump(report, open(out, "w"), indent=1)
    print("report", out)


if __name__ == "__main__":
    main()
