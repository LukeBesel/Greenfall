#!/usr/bin/env bash
# Runs all GUT unit tests headless, then the save/load round trip. Exit code is non-zero on failure.
# [health] The round trip must also exit cleanly: a crash at quit (e.g. SIGABRT, code 134) fails the run.
# Set SKIP_ROUNDTRIP=1 for a quick unit-test-only run; extra args are passed to GUT.
# [perf] The GUT run and the check_exit steps are separate processes: they run side by side
# (tools/check_exit.sh keeps one of its slots free while GUT runs). GUT's output is printed whole
# when it ends (also in screenshots/run_tests_gut.log). RUN_TESTS_SERIAL=1: GUT first, then the
# steps one after another, as before.
cd "$(dirname "$0")/.."
mkdir -p screenshots
# [perf] Low priority, and (renders) one core left free: helper boxes were restarted in the middle of
# long renders and full test runs with every core at 100% for many minutes. Nothing leaks between
# runs (checked: no Xvfb left, /tmp and disk flat), so the suspect is the box's own agent starved of
# CPU. Not proven; this costs nothing. LP_NUM_THREADS is Mesa llvmpipe's thread count.
renice -n 10 -p $$ >/dev/null 2>&1 || true
# Twice: after a merge that brings new models, one pass can leave a model on its old import (a part
# missing from Lumi's .glb gave a SCRIPT ERROR at every game start until the second pass).
godot --headless --import --path . >/dev/null 2>&1 || true
godot --headless --import --path . >/dev/null 2>&1 || true
gut() {
	godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit -glog=1 "$@"
}
if [ "${SKIP_ROUNDTRIP:-0}" = "1" ]; then
	gut "$@"
	exit $?
fi
# Side by side needs GUT's user:// apart from the steps' (GUT tests write settings.cfg and saves the
# steps would read half-written): only Linux can move it (XDG_DATA_HOME).
[ "$(uname -s)" = "Linux" ] || RUN_TESTS_SERIAL=1
if [ "${RUN_TESTS_SERIAL:-0}" = "1" ]; then
	gut "$@" || exit $?
	CHECK_EXIT_JOBS=1 tools/check_exit.sh
	exit $?
fi
t0=$(date +%s)
gut_home=$(mktemp -d)
XDG_DATA_HOME="$gut_home" gut "$@" >screenshots/run_tests_gut.log 2>&1 &
gut_pid=$!
CHECK_EXIT_BUSY_PID=$gut_pid tools/check_exit.sh
steps=$?
wait "$gut_pid"
gut_code=$?
cat screenshots/run_tests_gut.log
# [green] CHECK_EXIT_RETRY=1 (Build game): up to 3 test files with a failing test are run once more on
# their own (CI raced a film timer in one of 1,916 tests now and then). One that passes is FLAKY.
if [ "$gut_code" -ne 0 ] && [ "${CHECK_EXIT_RETRY:-0}" = "1" ]; then
	bad=$(python3 - screenshots/run_tests_gut.log <<'PY'
import re, sys
t = re.sub(r"\x1b\[[0-9;]*m", "", open(sys.argv[1], errors="replace").read())
t = t.split("= Run Summary")[-1].split("Totals")[0]
out, cur = [], None
for line in t.splitlines():
    if line.startswith("res://"):
        cur = line.strip()
    elif "[Failed]" in line and cur and cur not in out:
        out.append(cur)
print(",".join(out))
PY
)
	n=$(echo "$bad" | tr ',' '\n' | grep -c .)
	if [ "$n" -ge 1 ] && [ "$n" -le 3 ]; then
		echo "[run_tests] GUT retrying once: $bad"
		XDG_DATA_HOME="$gut_home" gut -gtest="$bad" >screenshots/run_tests_gut_retry.log 2>&1
		gut_code=$?
		grep -E "Passing Tests|Failing Tests|\[Failed\]" screenshots/run_tests_gut_retry.log
		[ "$gut_code" -eq 0 ] && echo "[run_tests] FLAKY GUT: $bad failed once, passed on the retry"
	fi
fi
rm -rf "$gut_home"
echo "[run_tests] GUT exit $gut_code, check_exit exit $steps, $(( $(date +%s) - t0 )) s in all"
[ "$gut_code" -eq 0 ] && [ "$steps" -eq 0 ]
