#!/usr/bin/env bash
# [perf] The speed test (F9, systems/perf_bench.gd) leaves the game as it found it, and reports.
# One headless run: a new game is put through one plain load (the control), a real F9 key starts the
# test at a quarter of its length, and the state after it must be the control's: the whole save
# (three clock values apart, within 2 s) and Lumi's place. The route must really have been played
# (Lumi moved, junk was scooped, the map opened), frames timed, the card shown, the report written.
#   tools/check_bench.sh           the check
#   tools/check_bench.sh --fault   keeps what the route did: must FAIL (exit 1)
#   tools/check_bench.sh --late    the late-game case (Shift+F9): the start area grown and a crew of
#                                  26 set up in memory first; the save, the world (dirty cells, hex
#                                  levels, robots, junk) and the profile must still be the control's
# Log: screenshots/check_bench.log. Numbers are not judged (headless).
cd "$(dirname "$0")/.."
mkdir -p screenshots
log=screenshots/check_bench.log
extra=""; late=0
for a in "$@"; do
	case "$a" in
		--fault) extra="$extra --bench-fault" ;;
		--late) extra="$extra --bench-late"; late=1; log=screenshots/check_bench_late.log ;;
	esac
done
timeout -k 30 "${CHECK_EXIT_TIMEOUT:-1800}" godot --headless --path . -- --fresh --orbit --no-intro --bench --bench-key --bench-control --bench-diff --bench-scale=0.25 $extra --save-dir=check_bench_$$ >"$log" 2>&1
code=$?
grep -a "^\[bench\]" "$log"
fail=0
[ "$code" -ne 0 ] && { echo "[check_bench] FAIL exit $code"; fail=1; }
grep -aq "SCRIPT ERROR" "$log" && { echo "[check_bench] FAIL script error"; grep -a -m3 -A2 "SCRIPT ERROR" "$log"; fail=1; }
grep -aq "^\[bench\] PASS the save" "$log" || { echo "[check_bench] FAIL the state was not shown to be the same"; fail=1; }
python3 - "$log" "$late" <<'PY' || fail=1
import re, sys
t = open(sys.argv[1], errors="replace").read()
bad = []
m = re.search(r"\[bench\] route played: Lumi moved (\d+) m, (-?\d+) pieces of junk scooped, map opened (\w+)", t)
late = sys.argv[2] == "1"  # late game: the ground is clean, there is nothing to scoop
if late and not re.search(r"\[bench\] late game: (\d+) hexes grown, 26 robots", t):
    bad.append("the late game was not set up")
if not m or int(m.group(1)) < 20 or (int(m.group(2)) < 1 and not late) or m.group(3) != "true":
    bad.append("the route was not played (%s)" % (m.group(0) if m else "no route line"))
m = re.search(r"\[bench\] Greenfall speed test(?: \(late game\))?: (\d+) fps avg, (\d+) fps 1% low, longest frame (\d+) ms", t)
if not m or int(m.group(1)) <= 0 or int(m.group(2)) <= 0:
    bad.append("no frame rate in the summary")
m = re.search(r"\[bench\] card shown: (\d+) labels, pause menu hint: (.+)", t)
if not m or int(m.group(1)) < 18 or "F9" not in m.group(2):
    bad.append("the card or the pause menu's hint is missing")
if not re.search(r"\[bench\] saved to \S+perf_report\.json", t):
    bad.append("no report file")
for b in bad:
    print("[check_bench] FAIL " + b)
sys.exit(1 if bad else 0)
PY
[ "$fail" -eq 0 ] && echo "[check_bench] PASS"
exit $fail
