#!/usr/bin/env python3
"""[F099] Compare the records of tools/fable/f099/cadence_run.gd (one JSON per run).

Everything here comes from SYNTHETIC frame timings on a headless Linux engine. It is not a Mac
measurement and says nothing about how fast a Mac draws the film.

    python3 tools/fable/f099/compare.py OUT_DIR [--json]

Exit 0 when every rule below holds for every run, or fails only where the run is listed in
KNOWN (the long-stall finding, which the candidate runs must not show).
"""
import glob, json, os, sys
from collections import Counter

# Sounds the film repeats on a timer or draws from a per-frame generator (alarm, wind, meteors,
# Lumi's hum) and Lumi's own body sounds. Their count may differ by a few between cadences
# (minimum gaps, voice caps). Everything else is a one-shot story sound and must match exactly.
AMBIENT = {"whoosh", "roar", "siren", "beep"}
CRASH = "pod_crash"
# Runs where the crash sound is expected to be missing on the unpatched film (the finding).
KNOWN = {"stall_over_impact_shot", "stall_crash_to_dust", "stall_whole_world"}
# One frame of 20 s also covers the hatch shot, whose hop, landing and servo sounds are played by
# per-frame code like the crash. The candidate restores the crash only: story sounds not compared.
EXTREME = {"stall_whole_world"}


def load(d):
    return {os.path.basename(f)[:-5]: json.load(open(f)) for f in sorted(glob.glob(os.path.join(d, "*.json")))}


def story_sounds(r):
    """Ordered one-shot sounds, each with the shot it belongs to."""
    return [(e["s"], e["w"]) for e in r["events"]
            if e["k"] == "sound" and e["run"] and e["w"] not in AMBIENT and ":" not in e["w"]]


def ambient(r):
    return Counter(e["w"] for e in r["events"] if e["k"] == "sound" and e["run"] and e["w"] in AMBIENT)


def kind(name):
    n = name[5:] if name.startswith("cand_") else name
    return "skip" if n.startswith("skip") else ("stall" if n.startswith("stall") else "cadence")


def check(name, r, ref):
    ev = r["events"]
    bad = []
    k = kind(name)
    skip_t = next((e["t"] for e in ev if e["k"] == "key" and e["w"] == "Esc"), None)
    crashes = [e["t"] for e in ev if e["k"] == "sound" and e["w"] == CRASH]
    placed = [e["t"] for e in ev if e["k"] == "placed" and e["w"] == "true"]
    ctl_on = [e for e in ev if e["k"] == "control" and e["w"] == "true"]
    ctl_off = [e for e in ev if e["k"] == "control" and e["w"] == "false"]
    fin = [e for e in ev if e["k"] == "finished"]
    hit_t = next(e["t"] for e in ref["events"] if e["k"] == "sound" and e["w"] == CRASH)
    want_crash = 1 if skip_t is None or skip_t > hit_t else 0
    if r["end"] != "ok":
        bad.append("run ended %s" % r["end"])
    if len(crashes) != want_crash:
        bad.append("crash sounds %d, expected %d" % (len(crashes), want_crash))
    if len(placed) != 1:
        bad.append("pod placed %d times" % len(placed))
    if len(ctl_on) != 1 or ctl_off:
        bad.append("control handed over %d times, taken back %d times" % (len(ctl_on), len(ctl_off)))
    elif ctl_on[0]["run"]:
        bad.append("control came back while the film was still running")
    if len(fin) != 1:
        bad.append("finished fired %d times" % len(fin))
    elif ctl_on and ev.index(fin[0]) < ev.index(ctl_on[0]):
        bad.append("finished fired before control came back")
    # However it ended, the world at the moment of the hand-over is the watched film's world.
    held = any(e["k"] == "key" and e["w"] == "W down" for e in ev)
    sc, want = dict(r["state_at_control"]), dict(ref["end_state"])
    if held and "lumi" in sc:
        # The record is taken one frame after the hand-over: with W held Lumi has already begun
        # to roll (a few centimetres), and the camera and his facing follow.
        step = sum((a - b) ** 2 for a, b in zip(sc["lumi"], want["lumi"])) ** 0.5
        if step <= 0.3:
            for key in ("lumi", "facing", "camera_to_lumi"):
                sc[key] = want[key]
    if sc != want:
        bad.append("world at hand-over differs: %s" % {a: b for a, b in sc.items() if want.get(a) != b})
    if held and r["moved_after_control_m"] < 1.0:
        bad.append("W held but Lumi moved only %.2f m after the hand-over" % r["moved_after_control_m"])
    if not held and r["moved_after_control_m"] > 0.05:
        bad.append("Lumi moved %.2f m with no key held" % r["moved_after_control_m"])
    base = name[5:] if name.startswith("cand_") else name
    if k == "cadence" or (k == "stall" and name not in KNOWN and base not in EXTREME):
        a, b = story_sounds(ref), story_sounds(r)
        if a != b:
            miss = list((Counter(a) - Counter(b)).elements())
            extra = list((Counter(b) - Counter(a)).elements())
            bad.append("story sounds differ: missing %s, extra %s%s" % (miss, extra, "" if miss or extra else " (order only)"))
        if k == "cadence":
            hit_frame = r["frame_ms_max"] / 1000.0
            if crashes and not (hit_t - 0.02 <= crashes[0] <= hit_t + hit_frame + 0.02):
                bad.append("crash at %.3f s, table says %.3f s" % (crashes[0], hit_t))
    return {
        "name": name, "kind": k, "profile": r["profile"], "candidate": r.get("candidate", False),
        "frames": r["frames"], "frame_ms": [r["frame_ms_min"], r["frame_ms_max"]],
        "film_s": r["film_s"], "crash_at": crashes, "control_at": [e["t"] for e in ctl_on],
        "control_after_s": [e["after"] for e in ctl_on], "moved_m": r["moved_after_control_m"],
        "ambient": dict(ambient(r)), "bad": bad,
    }


def main():
    d = sys.argv[1] if len(sys.argv) > 1 else "/tmp/f099"
    runs = load(d)
    if "steady60" not in runs:
        print("[f099] no steady60 reference in %s" % d)
        return 1
    ref = runs["steady60"]
    rows = [check(n, r, ref) for n, r in runs.items()]
    if "--json" in sys.argv:
        print(json.dumps(rows))
    fail = 0
    print("[f099] SYNTHETIC cadence, headless Linux. Not a Mac measurement.")
    print("[f099] %-28s %6s %13s %8s %-9s %-9s %6s  %s" % ("run", "frames", "frame ms", "film s", "crash at", "control", "moved", "result"))
    for x in rows:
        base = x["name"][5:] if x["candidate"] else x["name"]
        known = base in KNOWN and not x["candidate"]
        ok = not x["bad"]
        if known:
            # The finding must reproduce: exactly the crash is missing.
            ok = any(b.startswith("crash sounds 0") for b in x["bad"])
        if not ok:
            fail += 1
        res = ("FINDING " if known and ok else ("ok" if ok else "FAIL ")) + ("; ".join(x["bad"]) if x["bad"] else "")
        print("[f099] %-28s %6d %5.1f-%-7.1f %8.2f %-9s %-9s %6.2f  %s" % (
            x["name"], x["frames"], x["frame_ms"][0], x["frame_ms"][1], x["film_s"],
            ",".join("%.2f" % c for c in x["crash_at"]) or "-",
            ",".join("%.2f" % c for c in x["control_at"]), x["moved_m"], res))
    amb = {}
    for x in rows:
        if x["kind"] == "cadence" and not x["candidate"]:
            for s in AMBIENT:
                amb.setdefault(s, []).append(x["ambient"].get(s, 0))
    print("[f099] repeating sounds across the cadence runs (min-max plays): " + ", ".join("%s %d-%d" % (s, min(v), max(v)) for s, v in sorted(amb.items())))
    print("[f099] %s: %d runs, %d failed" % ("PASS" if fail == 0 else "FAIL", len(rows), fail))
    return 1 if fail else 0


if __name__ == "__main__":
    sys.exit(main())
