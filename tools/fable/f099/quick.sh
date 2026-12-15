#!/usr/bin/env bash
# [F099] The four runs tests/test_fable_099.gd checks (about 3 minutes on 4 cores): the steady
# reference, a hitchy run with W held, and the long stall over the crash without and with the
# candidate. SYNTHETIC cadence, not a Mac measurement.   tools/fable/f099/quick.sh OUT_DIR
cd "$(dirname "$0")/../../.."
out=${1:-/tmp/f099_quick}
rm -rf "$out"; mkdir -p "$out"
cat <<'L' | sed "s#OUT#$out#" | xargs -P 4 -L 1 tools/fable/f099/run.sh
steady60 steady60 OUT
hold_hitchy hitchy OUT --f099-hold --f099-seed=4
stall_crash_to_dust steady60 OUT --f099-stall=76.5:2.7
cand_stall_crash_to_dust steady60 OUT --f099-stall=76.5:2.7 --f099-candidate
L
python3 tools/fable/f099/compare.py "$out" --json
