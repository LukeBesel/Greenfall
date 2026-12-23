#!/usr/bin/env bash
# Ochre's finish film must leave the world as it found it however it ends: watched to the end,
# skipped at the first moment, in the middle, in the last fade, or paused and then skipped.
# Each case is a headless run of the real game on Ochre at 100% clean (needs the film hook in
# systems/homeward_director.gd, /workspace/shared_patches/finish.patch until it is merged). The
# film compares what it could disturb before and after itself ("same world") and prints the end
# state; every case must print the same end state and reach the game's own "restored" report.
# The game keeps running under the film and writes notes of its own in that time, so the first
# case is a run with no film at all: a film case may only show notes that run shows too.
#   tools/ochre_finish_check.sh            all cases (about 15 minutes)
#   tools/ochre_finish_check.sh --quick    watched + skipped in the middle
# Logs: screenshots/ochre_finish_check_*.log. Exit 1 on a difference, a script error or a crash.
cd "$(dirname "$0")/.."
mkdir -p screenshots
GD=${GODOT_WRAPPER:-godot}
cases="nofilm:-1:-1 watch:-1:-1 start:0.2:-1 middle:17:-1 fade:38.4:-1 paused:-1:12"
[ "$1" = "--quick" ] && cases="nofilm:-1:-1 watch:-1:-1 middle:17:-1"
fail=0
ref=""
for c in $cases; do
	IFS=: read -r name skip pause <<<"$c"
	log="screenshots/ochre_finish_check_${name}.log"
	args="--fresh --planet-start=ochre --orbit-planet=ochre --orbit --no-intro --all-tech --planet-restore=40 --ochre-finish-state --quit-after=${OCHRE_FINISH_QUIT:-200} --save-dir=ochre_finish_check_${name}_$$"
	[ "$name" = "nofilm" ] && args="$args --ochre-finish-control"
	[ "$skip" != "-1" ] && args="$args --ochre-finish-skip-at=$skip"
	[ "$pause" != "-1" ] && args="$args --ochre-finish-pause-at=$pause --ochre-finish-skip-at=$((pause + 3))"
	code=0
	if [ -z "$OCHRE_FINISH_REUSE" ]; then  # OCHRE_FINISH_REUSE=1 judges the logs of the last run again
		timeout -k 30 1500 $GD --headless --path . --fixed-fps 10 -- $args >"$log" 2>&1
		code=$?
	fi
	state=$(grep -a "^\[ochre-finish\] end state:" "$log" | tail -1 | sed 's/^\[ochre-finish\] end state: //')
	same=$(grep -a "^\[ochre-finish\] same world:" "$log" | tail -1)
	if [ "$code" -ne 0 ] || grep -aq "SCRIPT ERROR" "$log" || [ -z "$state" ]; then
		echo "[ochre_finish_check] FAIL $name: exit $code, script error or no end state (see $log)"
		grep -a -m5 -A2 "SCRIPT ERROR" "$log"
		fail=1
		continue
	fi
	notes=$(grep -a "^\[ochre-finish\] notes the game wrote meanwhile:" "$log" | tail -1 | sed 's/^.*meanwhile: //')
	if [ "$name" = "nofilm" ]; then
		# With no film the story simply moves on (the next voice line), so only its notes count.
		base=",$notes,"
		echo "[ochre_finish_check] no film: the game itself wrote ${notes:-nothing} in that time"
		continue
	else
		extra=""
		for n in ${notes//,/ }; do
			case "$base" in *",$n,"*) ;; *) extra="$extra $n" ;; esac
		done
		if [ -n "$extra" ]; then
			echo "[ochre_finish_check] FAIL $name: notes changed that a run with no film leaves alone:$extra"
			fail=1
			continue
		fi
	fi
	if ! echo "$same" | grep -q "same world: true"; then
		echo "[ochre_finish_check] FAIL $name: the film changed the world. $same"
		fail=1
		continue
	fi
	if ! grep -aq "^\[home\] planet 1 ochre restored" "$log"; then
		echo "[ochre_finish_check] FAIL $name: the game's own report did not follow the film (see $log)"
		fail=1
		continue
	fi
	if [ -z "$ref" ]; then
		ref="$state"
		echo "[ochre_finish_check] PASS $name: $state"
	elif [ "$state" != "$ref" ]; then
		echo "[ochre_finish_check] FAIL $name: the world differs from the watched film"
		echo "  watched: $ref"
		echo "  $name: $state"
		fail=1
	else
		echo "[ochre_finish_check] PASS $name: same world as the watched film ($(grep -a '^\[ochre-finish\] over at' "$log" | tail -1 | sed 's/^\[ochre-finish\] //'))"
	fi
done
exit $fail
