#!/usr/bin/env bash
# [F129] Every case of tools/fable/f129/tick_run.gd and its Continue, in throwaway data folders.
#   tools/fable/f129/run_all.sh [OUTDIR] [JOBS]     (GODOT=path/to/godot to pick the engine)
# Prints one line per case; exit 1 if any check failed. About 2.5 minutes a case on one core.
set -u
cd "$(dirname "$0")/../../.."
G="${GODOT:-godot}"
OUT="${1:-$(mktemp -d)}"
JOBS="${2:-4}"
mkdir -p "$OUT"
one() {
	local k="$1" data
	data="$(mktemp -d)"
	XDG_DATA_HOME="$data" timeout 600 "$G" --headless --path . -s tools/fable/f129/tick_probe.gd -- \
		--fresh --orbit --no-intro --hop-skip --save-dir="f129c$k" --f129-case="$k" --f129-out="$OUT/case_$k.json" >"$OUT/case_$k.log" 2>&1
	XDG_DATA_HOME="$data" timeout 600 "$G" --headless --path . -s tools/fable/f129/tick_probe.gd -- \
		--orbit --no-intro --hop-skip --save-dir="f129c${k}snap" --f129-resume="$OUT/case_$k.json" --f129-out="$OUT/resume_$k.json" >"$OUT/resume_$k.log" 2>&1
}
for k in 0 1 2 3 4 5 6 7; do
	one "$k" &
	while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do sleep 2; done
done
wait
python3 - "$OUT" <<'PY'
import json, sys, os
out = sys.argv[1]
bad = 0
print("case objective sale  first | at the save: step wallet bale | file = save | live after | Continue: rocket Lumi(m) home-row bale step-later flew-home | failed")
for k in range(8):
    try:
        c = json.load(open(os.path.join(out, "case_%d.json" % k)))
        r = json.load(open(os.path.join(out, "resume_%d.json" % k)))
    except Exception as e:
        print(k, "MISSING", e); bad += 1; continue
    a, f, l = c["at_save"], c["file"], c["live"]
    same = abs(f["cubes"] - a["cubes"]) < 1e-6 and f["step"] == a["step"] and f["bale"] == a["bale"]
    fails = c["fails"] + r["fails"]
    bad += len(fails)
    hr = r.get("home_row", {})
    print("%d    %-9s %-5s %-5s | %d %7.2f %-5s | %-5s | step %d wallet %.2f | %s %5.1f %-5s %-5s %s %s | %d %s" % (
        k, c["objective_at"], c["sale_at"], "obj" if c["objective_first"] else "sale", a["step"], a["cubes"], a["bale"], same,
        l["ob_step"], l["cubes"], r["first"]["rocket_site"], r.get("lumi_to_pad_m", -1), hr.get("list", {}).get("first"), r["first"]["bale"],
        r.get("later", {}).get("ob_step"), r.get("flew_home"), len(fails), "; ".join(fails)))
sys.exit(1 if bad else 0)
PY
