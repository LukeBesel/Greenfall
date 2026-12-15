#!/usr/bin/env bash
# [F099] Every synthetic cadence case, three at a time, then the comparison (compare.py).
# NOT a Mac measurement. About 11 minutes on 4 cores.   tools/fable/f099/sweep.sh [OUT_DIR]
cd "$(dirname "$0")/../../.."
out=${1:-/tmp/f099}
mkdir -p "$out"
R=tools/fable/f099/run.sh
cat <<'L' | sed "s#OUT#$out#" | xargs -P 3 -L 1 $R
steady60 steady60 OUT
steady30 steady30 OUT
promotion promotion OUT
missed60 missed60 OUT
hitchy hitchy OUT
hitchy_s2 hitchy OUT --f099-seed=2
hitchy_s3 hitchy OUT --f099-seed=3
cuts cuts OUT
slow20 slow20 OUT
hold_cuts cuts OUT --f099-hold
hold_hitchy hitchy OUT --f099-hold --f099-seed=4
skip_start hitchy OUT --f099-skip-at=0.3 --f099-hold
skip_mid hitchy OUT --f099-skip-at=40
skip_pre_crash cuts OUT --f099-skip-at=76.4
skip_post_crash cuts OUT --f099-skip-at=76.7 --f099-hold
skip_late hitchy OUT --f099-skip-at=100
skip_in_handoff hitchy OUT --f099-skip-at=115 --f099-hold
skip_last_frame steady60 OUT --f099-skip-at=117.27
stall_over_crash steady60 OUT --f099-stall=76.5:1.0
stall_over_impact_shot steady60 OUT --f099-stall=74.0:6.0
stall_into_handoff steady60 OUT --f099-stall=113.0:2.0
stall_past_end steady60 OUT --f099-stall=112.0:8.0 --f099-hold
stall_crash_to_dust steady60 OUT --f099-stall=76.5:2.7
stall_whole_world steady60 OUT --f099-stall=70.0:20.0
cand_steady60 steady60 OUT --f099-candidate
cand_cuts cuts OUT --f099-candidate
cand_stall_over_impact_shot steady60 OUT --f099-stall=74.0:6.0 --f099-candidate
cand_stall_crash_to_dust steady60 OUT --f099-stall=76.5:2.7 --f099-candidate
cand_stall_whole_world steady60 OUT --f099-stall=70.0:20.0 --f099-candidate
cand_skip_pre_crash cuts OUT --f099-skip-at=76.4 --f099-candidate
L
python3 tools/fable/f099/compare.py "$out"
