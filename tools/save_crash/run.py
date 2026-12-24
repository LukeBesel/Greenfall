#!/usr/bin/env python3
"""Kill and power-loss sweep over every write of a save (see crash_node.gd for the cases).

  gcc -shared -fPIC -O2 -o /tmp/crashfs.so tools/save_crash/crashfs.c -ldl
  python3 -I tools/save_crash/run.py --godot GODOT --shim /tmp/crashfs.so --work /tmp/crash [--scn A,B,...]

--godot may be a wrapper that takes "NAME TIMEOUT args" (--wrap). For every point: `kill` = the disk as it
was; `empty`, `nul`, `half` = power loss, every file written during the act cut that way (never synced);
`prof`, `slot` = only the profile files, only the world files came back empty;
the seed's files are an hour old. A loss is anything under the last save made before the act.
"""
import argparse, json, os, shutil, subprocess, time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))


def run(a, phase, extra, env=None):
    e = dict(os.environ)
    data = os.path.join(a.work, "data")
    base = ["--headless", "--path", REPO] if not a.wrap else []
    args = base + ["-s", "res://tools/save_crash/crash.gd", "--", "--save-dir=sc_boot", "--o011-phase=" + phase] + extra
    e.update(env or {})
    if a.wrap:
        cmd = [a.wrap, a.name, "550"] + args
        user = "/workspace/xdg/%s/data" % a.name
    else:
        for k in ("DATA", "CACHE", "CONFIG"):
            e["XDG_%s_HOME" % k] = data
        cmd = [a.godot] + args
        user = data
    p = subprocess.run(cmd, cwd=REPO, env=e, capture_output=True, text=True, timeout=3600)
    open(os.path.join(a.work, phase + ".log"), "w").write(p.stdout + p.stderr)
    return p.returncode, os.path.join(user, "godot/app_userdata/Greenfall")


def cut(path, how):
    n = os.path.getsize(path)
    with open(path, "r+b") as f:
        if how == "empty":
            f.truncate(0)
        elif how == "half":
            f.truncate(n // 2)
        else:
            f.write(b"\0" * n)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", default="godot")
    ap.add_argument("--wrap", default="")
    ap.add_argument("--name", default="crash_sweep")
    ap.add_argument("--shim", required=True)
    ap.add_argument("--work", required=True)
    ap.add_argument("--scn", default="A,B,C,S,F,N,D,P,M,X")
    ap.add_argument("--full", action="store_true", help="a disk that refuses (full, read-only) from every point on, instead of kills")
    a = ap.parse_args()
    shutil.rmtree(a.work, ignore_errors=True)
    os.makedirs(a.work)
    user = "/workspace/xdg/%s/data/godot/app_userdata/Greenfall" % a.name if a.wrap else os.path.join(a.work, "data/godot/app_userdata/Greenfall")
    for d in os.listdir(user) if os.path.isdir(user) else []:
        if d.startswith("saves_"):
            shutil.rmtree(os.path.join(user, d))
    rc, user = run(a, "seed", ["--o011-scn=" + a.scn])
    assert rc == 0, "seed failed, see seed.log"
    if a.full:
        return full(a, user)
    old = time.time() - 3600
    for r, _, fs in os.walk(user):
        for f in fs:
            os.utime(os.path.join(r, f), (old, old))
    snap = os.path.join(a.work, "snap")
    t0 = time.time() - 1
    rc, _ = run(a, "act", ["--o011-scn=" + a.scn],
                {"LD_PRELOAD": a.shim, "O011_ROOT": user, "O011_SNAP": snap, "O011_LOG": os.path.join(a.work, "ops.txt")})
    assert rc == 0, "act failed, see act.log"
    ops = {}
    for l in open(os.path.join(a.work, "ops.txt")):
        c = l.rstrip("\n").split("\t")
        ops[int(c[0])] = c[1] + " " + c[2].split("Greenfall/")[-1].split("/", 1)[-1]
    cases = []
    for scn in a.scn.split(","):
        d = os.path.join(user, "saves_seed%s_round" % scn)
        pts = sorted(os.listdir(os.path.join(snap, "saves_seed%s_round" % scn)))
        srcs = [(os.path.join(snap, "saves_seed%s_round" % scn, p), int(p)) for p in pts] + [(d, 9999)]
        for src, n in srcs:
            for how in ("kill", "empty", "nul", "half", "prof", "slot"):
                name = "z%s%04d%s" % (scn, n, how)
                dst = os.path.join(user, "saves_%s_round" % name)
                shutil.copytree(src, dst)
                if how != "kill":
                    hit = 0
                    for r, _, fs in os.walk(dst):
                        for f in fs:
                            q = os.path.join(r, f)
                            if {"prof": "profile", "slot": "slot_"}.get(how, "") in f and os.path.getmtime(q) > t0 and os.path.getsize(q):
                                cut(q, "empty" if how in ("prof", "slot") else how)
                                hit += 1
                    if not hit:
                        shutil.rmtree(dst)
                        continue
                cases.append((name, scn, n, how))
    lst = os.path.join(a.work, "list.txt")
    open(lst, "w").write("".join("%s %s\n" % c[:2] for c in cases))
    rc, _ = run(a, "check", ["--o011-list=" + lst, "--o011-out=" + os.path.join(a.work, "out.json")])
    out = json.load(open(os.path.join(a.work, "out.json")))
    bad = 0
    for name, scn, n, how in cases:
        r = out[name]
        why = judge(scn, r, out["z%s9999kill" % scn])
        c = r.get("cont", {})
        bad += bool(why)
        print("%s %s %04d %-5s before %-42s choice %s played %s planet %s cubes %s parts %s %s" % (
            "LOSS" if why else "ok  ", scn, n, how, ops.get(n, "(end)"), r["choice"], "".join("ny"[int(x)] for x in r["played"]),
            c.get("planet"), c.get("cubes"), c.get("parts"), why or ""))
    print("cases %d, losses %d" % (len(cases), bad))
    for d in os.listdir(user):
        if d.startswith("saves_z"):
            shutil.rmtree(os.path.join(user, d))


def full(a, user):
    """Every write refused from change K on; the game goes on. Then it dies, or the disk has room and it saves."""
    cases = []
    for scn in a.scn.split(","):
        for mode in ("none", "enospc", "eacces", "held"):
            for k in range(1, 15) if mode != "none" else [1]:
                for again in "01" if mode != "none" else "0":
                    name = "z%s%s%02d%s" % (scn, mode, k, again)
                    shutil.copytree(os.path.join(user, "saves_seed%s_round" % scn), os.path.join(user, "saves_%s_round" % name))
                    cases.append((name, scn, k, mode, again))
    lst = os.path.join(a.work, "list.txt")
    open(lst, "w").write("".join("%s %s %s %s %s\n" % c for c in cases))
    rc, _ = run(a, "full", ["--o011-list=" + lst], {"LD_PRELOAD": a.shim, "O011_ROOT": user, "O011_LOG": os.path.join(a.work, "ops.txt")})
    said = {l.split()[2]: l.strip() for l in open(os.path.join(a.work, "full.log")) if l.startswith("[save_crash] full ")}
    rc, _ = run(a, "check", ["--o011-list=" + lst, "--o011-out=" + os.path.join(a.work, "out.json")])
    out = json.load(open(os.path.join(a.work, "out.json")))
    bad = 0
    for name, scn, k, mode, again in cases:
        why = judge(scn, out[name], out["z%snone010" % scn])
        if scn == "N" and " rc=1 " in said.get(name, "") and mode != "eacces" and out[name]["cont"]["cubes"] < 1000:
            why = "New Game was refused, and the old game is gone"
        c = out[name].get("cont", {})
        bad += bool(why)
        print("%s %s cubes %s parts %s choice %s %s" % ("LOSS" if why else "ok  ", said.get(name, name), c.get("cubes"), c.get("parts"), out[name]["choice"], why or ""))
    print("cases %d, losses %d" % (len(cases), bad))
    for d in os.listdir(user):
        if d.startswith("saves_z"):
            shutil.rmtree(os.path.join(user, d))


def end(l):
    planet = {str(w["slot"]): w["planet"] for w in l["worlds"]}  # which slot number a planet got does not matter
    return {"planet": l["planet"], "cubes": l["cubes"], "parts": l["parts"], "carry": l["carry"], "kit": l["kit_robots"], "lift": l["lift"],
            "tier": l["rocket_tier"], "worlds": sorted(planet.values()),
            # a parked world's own Parts figure is not used: the shared receipt is (campaign_parts.gd)
            "saves": {planet[s]: v and {k: v[k] for k in ("cubes", "crew")} for s, v in l["slots"].items()}}


def judge(scn, r, ref):
    """'' or what was lost, against what the seed saved and the run without a crash."""
    if scn == "X":
        return "" if r["fov"] == 72.0 and 0.29 < r["master"] < 0.34 else "settings lost: fov %s volume %s" % (r["fov"], r["master"])
    if scn == "D":
        return "" if r["choice"] == 1 and r["go"] and end(r["cont"]) == end(ref["cont"]) else "profile 1 changed"
    if not r["go"] and scn != "N":
        return "nothing to continue"
    if scn in "ABC":
        a, b = end(r["settle"]), end(ref["settle"])
        return "; ".join("%s %s, without a crash %s" % (k, a[k], b[k]) for k in a if a[k] != b[k])
    c = r["cont"]
    if scn == "N":
        new = c["parts"] == 0 and c["cubes"] in (0, 5) and len(c["worlds"]) == 1
        whole = len(c["worlds"]) == 2 and c["cubes"] > 1000 and c["parts"] > 0
        gone = not r["go"] and not any(r["played"])  # both games erased: the title offers a new one
        return "" if new or whole or gone else "old and new game mixed: %s worlds" % len(c["worlds"])
    if scn == "P":
        if r["played"][:2] != [True, True]:
            return "a profile looks unplayed"
        return "" if c["cubes"] > 100 else "wrong game"
    if len(c["worlds"]) != 2 or c["slots"].get("1") is None or c["slots"].get("0") is None:
        return "a planet is missing: %s" % c["slots"]
    if c["cubes"] < (100 if scn == "M" else 1000):
        return "older than the last save (%s)" % c["cubes"]
    return "" if c["parts"] == ref["cont"]["parts"] else "parts %s not %s" % (c["parts"], ref["cont"]["parts"])


if __name__ == "__main__":
    main()
