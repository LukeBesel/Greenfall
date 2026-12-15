#!/usr/bin/env bash
# Planet music on the real globe (audio/music_hooks.gd --music-watch prints a [music] line
# whenever the planet, its score, the mood, the restoration or the ambience bed changes):
#   1. Verdance: its own score, no planet bed (its ambience is the wildlife and the life bed).
#   2. The globe as Ochre (--orbit-planet=ochre): Ochre's score and Ochre's bed with its loops.
#   3. The ending (--homecoming): the orbital reunion (story/homecoming.gd; since the integration
#      snapshot it is the ending, BloomFinale's "[finale]" film is the separate one-planet release's)
#      keeps the homecoming mood through the film and its credits (ui/credits_roll.gd), then the
#      planet's own music comes back (it used to stay on the ending's tune).
# Each run ends on what it has seen (--music-watch-quit: the first [music] line, or the ending's
# mood come and gone), not on a clock: with four checks side by side the globe took longer to
# build than the old fixed 60 s and the run quit before the first line. --quit-after is only the
# guard against a hang.
#   tools/check_planet_music.sh      about 4 minutes headless
# Logs: screenshots/check_planet_music_*.log. Exit 1 on a failure, a script error or a crash.
# Nobody can listen here: this checks what the game asks the score to play, not how it sounds.
cd "$(dirname "$0")/.."
mkdir -p screenshots
fail=0

play() {  # name, then the run's arguments
	local name="$1"; shift
	log="screenshots/check_planet_music_${name}.log"
	timeout -k 30 "${CHECK_EXIT_TIMEOUT:-1800}" ${GODOT_WRAPPER:-godot} --headless --path . -- --fresh --orbit --no-intro --music-watch --save-dir=check_pm_${name}_$$ "$@" >"$log" 2>&1
	local code=$?
	if [ "$code" -ne 0 ] || grep -aq "SCRIPT ERROR" "$log"; then
		echo "[planet-music] FAIL $name: exit $code or a script error (see $log)"
		grep -a -m5 -A2 "SCRIPT ERROR" "$log"
		fail=1
	fi
}

want() {  # what it shows, pattern
	if grep -aqE "$2" "$log"; then
		echo "[planet-music] PASS $1"
	else
		echo "[planet-music] FAIL $1 (no line matches: $2)"
		grep -a "^\[music\]" "$log" | tail -n 6
		fail=1
	fi
}

never() {  # what it shows, pattern
	if grep -aqE "$2" "$log"; then
		echo "[planet-music] FAIL $1"
		grep -aE -m3 "$2" "$log"
		fail=1
	else
		echo "[planet-music] PASS $1"
	fi
}

play verdance --music-watch-quit=first --quit-after=1500
want "Verdance plays Verdance's score" "^\[music\].*planet=verdance theme=verdance mood=(base|explore|night)"
never "Verdance has no planet bed of its own" "^\[music\].*planet=verdance.* loops=[a-z]"

play ochre --orbit-planet=ochre --music-watch-quit=first --quit-after=1500
want "the globe as Ochre plays Ochre's score" "^\[music\].*planet=ochre theme=ochre"
want "and Ochre's bed: warm wind and heat buzz" "^\[music\].*bed=ochre loops=.*heat_buzz.*wind_warm"
never "nothing of Verdance's score on Ochre" "^\[music\].*planet=ochre theme=verdance"

play ending --homecoming=3 --time-scale=4 --music-watch-quit=ending --quit-after=1700
want "the ending is the homecoming film" "^\[home\] homecoming: the rocket rises to the Cradle"
want "the ending plays the homecoming mood" "^\[music\].*mood=homecoming"
if awk '/^\[home\] homecoming:/{film=1} film && /^\[credits\] done/{done=1} END{exit !done}' "$log"; then
	echo "[planet-music] PASS the ending's credits end"
else
	echo "[planet-music] FAIL the ending's credits end (no [credits] done after [home] homecoming)"
	grep -aE "^\[(home|credits)\]" "$log" | tail -n 4
	fail=1
fi
if awk '/^\[home\] homecoming:/{film=1} /^\[credits\] done/{film=0} film && /^\[music\]/ && !/mood=homecoming/{bad=1} END{exit bad}' "$log"; then
	echo "[planet-music] PASS the film and its credits keep the homecoming mood"
else
	echo "[planet-music] FAIL the mood left the homecoming before the credits ended"
	grep -aE "^\[(music|home|credits)\]" "$log" | tail -n 6
	fail=1
fi
if awk '/^\[credits\] done/{done=1} done && /^\[music\]/{last=$0} END{exit !(done && last ~ /mood=(base|explore|night)/)}' "$log"; then
	echo "[planet-music] PASS after the credits the planet's own music is back"
else
	echo "[planet-music] FAIL after the credits the mood is still the ending's"
	grep -a "^\[music\]" "$log" | tail -n 4
	fail=1
fi

if [ "$fail" -ne 0 ]; then
	echo "[planet-music] FAIL"
	exit 1
fi
echo "[planet-music] PASS"
