#!/usr/bin/env bash
# [F099] One run of the real opening film under a synthetic frame cadence (NOT a Mac measurement).
#   tools/fable/f099/run.sh NAME PROFILE OUT_DIR [extra --f099-* flags]
cd "$(dirname "$0")/../../.."
name=$1; profile=$2; out=$3; shift 3
mkdir -p "$out"
GD=${GODOT_WRAPPER:-godot}
timeout 480 $GD --headless --path . --fixed-fps 120 -s tools/fable/f099/cadence_run.gd -- \
	--fresh --orbit --intro --save-dir="f099_${name}_$$" \
	--f099-profile="$profile" --f099-out="$out/$name.json" "$@" >"$out/$name.log" 2>&1
code=$?
if grep -aq "SCRIPT ERROR" "$out/$name.log"; then code=3; fi
echo "[f099] $name ($profile $*): exit $code"
exit $code
