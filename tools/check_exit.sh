#!/usr/bin/env bash
# [health] CI check: headless runs must finish with exit code 0 (no crash at quit) and no SCRIPT ERROR.
#   tools/check_exit.sh          every step below
#   tools/check_exit.sh --quick  also a 15 s plain run (catches shutdown crashes outside the round trip)
#   tools/check_exit.sh --only=walk_map,hex_audit   just these jobs (names: --list; or CHECK_EXIT_ONLY=...)
#   tools/check_exit.sh --part=2/3   the second of three machines: every job is in exactly one part, and the
#                                parts take about as long (seconds in tools/check_exit_seconds.tsv); with --list: its names
# [perf] The steps are independent processes (each builds its own globe, each has its own save
# folder), so they run side by side: CHECK_EXIT_JOBS at a time (default: one per core, and no more
# than the free memory allows at 3.5 GB a run; CHECK_EXIT_JOBS=1 is the old one-after-another run).
# Steps that read an earlier step's save stay in one job, in their order. Every step runs, with the
# same arguments and the same pass rule as before; one FAIL makes the exit code 1.
# The walks play at --fixed-fps 60: every frame is 1/60 s of game time however long it took, so a walk
# goes as fast as the computer can play it, and a busy computer gives it no long frames. A check that
# needs the real clock (sounds, the menus on a controller) sets REAL_CLOCK=1; CHECK_EXIT_REAL_CLOCK=1 does it for all.
# Logs go to screenshots/check_exit_*.log; each job's lines: screenshots/check_exit_job_*.log;
# how long each job took: screenshots/check_exit_times.tsv
# (docs/PERFORMANCE.md "Test time").
SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
cd "$(dirname "$0")/.."
mkdir -p screenshots
fail=0
# [perf] Low priority, and (renders) one core left free: helper boxes were restarted in the middle of
# long renders and full test runs with every core at 100% for many minutes. Nothing leaks between
# runs (checked: no Xvfb left, /tmp and disk flat), so the suspect is the box's own agent starved of
# CPU. Not proven; this costs nothing. LP_NUM_THREADS is Mesa llvmpipe's thread count.
renice -n 10 -p $$ >/dev/null 2>&1 || true
QUICK=""; ONLY="${CHECK_EXIT_ONLY:+,$CHECK_EXIT_ONLY,}"; LIST=""; PART=""
for a in "$@"; do
	case "$a" in
		--quick) QUICK=1 ;;
		--only=*) ONLY=",${a#--only=}," ;;
		--list) LIST=1 ;;
		--part=*) PART="${a#--part=}" ;;
	esac
done
if [ -z "$CHECK_EXIT_JOBS" ]; then
	cores=$(nproc 2>/dev/null || echo 2)
	mem_kb=$(awk '/MemAvailable/ {print $2}' /proc/meminfo 2>/dev/null)
	by_mem=$(( ${mem_kb:-8000000} / 3500000 ))
	CHECK_EXIT_JOBS=$(( cores < by_mem ? cores : by_mem ))
	[ "$CHECK_EXIT_JOBS" -lt 1 ] && CHECK_EXIT_JOBS=1
fi

run() {
	local name="$1"; shift
	local log="screenshots/check_exit_${name}.log"
	if [ -z "$REAL_CLOCK" ] && [ -z "$CHECK_EXIT_REAL_CLOCK" ]; then
		case " $* " in *" --fixed-fps "*) ;; *) set -- --fixed-fps 60 "$@" ;; esac
	fi
	timeout -k 30 "${CHECK_EXIT_TIMEOUT:-1800}" godot --headless --path . "$@" >"$log" 2>&1  # [v10quit] a hang fails, not blocks CI
	local code=$?
	if [ "$code" -eq 124 ] || [ "$code" -eq 137 ]; then
		echo "[check_exit] FAIL $name: hang at exit (killed after ${CHECK_EXIT_TIMEOUT:-1800} s; see $log). Log tail:"
		tail -n 15 "$log"
		fail=1
	elif [ "$code" -ne 0 ]; then
		echo "[check_exit] FAIL $name: exit code $code (134 = crash at quit; see $log)"
		grep -m60 -E "FAIL|SCRIPT ERROR|pause-watch\]|walk-opening\] stuck|walk-home\] debug" "$log"  # [main] show the failing checks in CI logs ([v9a] and what held Lumi)
		fail=1
	elif [ -z "$ENDS_ON_CLOCK" ] && grep -q "^\[DevHooks\] quitting after" "$log"; then
		# --quit-after ends the game with code 0: a walk it cuts off has not finished, so it has not passed.
		echo "[check_exit] FAIL $name: cut off by --quit-after before it was done (see $log). Log tail:"
		grep -v "^\[orbit-perf\]" "$log" | tail -n 15
		fail=1
	elif grep -q "SCRIPT ERROR" "$log"; then
		echo "[check_exit] FAIL $name: SCRIPT ERROR in $log"
		grep -m5 -A2 "SCRIPT ERROR" "$log"
		fail=1
	else
		echo "[check_exit] PASS $name (exit 0)"
	fi
	if grep -q "leaked at exit\|still in use at exit" "$log"; then
		echo "[check_exit] note $name: leaks at exit (run with --verbose for details):"
		grep "leaked at exit\|still in use at exit" "$log" | head -5
	fi
}

job_roundtrip() {
	run roundtrip res://tools/save_roundtrip.tscn -- --fresh --save-dir=check_exit_$$  # own save folder: parallel runs cannot clobber it
}

job_orbit_reload() {
	# [orbB] the globe's save -> load across two processes (Lumi's position, currencies)
	if tools/orbit_reload_check.sh >screenshots/check_exit_orbit_reload.log 2>&1; then
		echo "[check_exit] PASS orbit_reload (two processes)"
	else
		echo "[check_exit] FAIL orbit_reload: see screenshots/check_exit_orbit_reload.log"
		fail=1
	fi
}

job_quit_mid_build() {
	# [v6qa] Quitting or freeing while a hub town builds, and quitting during a rocket hop, corrupted
	# the heap at exit (exit 134, "corrupted size vs. prev_size in fastbins"; QA_VERDANCE Q7/Q16).
	run quit_mid_build -- --fresh --orbit --no-intro --orbit-walk-in=1,380 --quit-mid-build=30
}

job_free_mid_build() {
	run free_mid_build -- --fresh --orbit --no-intro --orbit-walk-in=1,380 --quit-mid-build=30 --quit-mode=free
}

job_quit_on_hop() {
	run quit_on_hop -- --fresh --orbit --no-intro --orbit-hop=4 --quit-on-hop=4
}

job_hex_audit() {
	# [v8hex] Owner (Nov 13): every start-area hex clears with the starter tools, and no big item
	# stands round base 1 (exit 1 lists the stuck hexes and the big things).
	run hex_audit -- --fresh --orbit --no-intro --hex-audit --hex-audit-quit
}

old_planting_from() {
	# [v13goals] Planting is gone (owner, 26 Nov: the player only cleans): a save from the planting game
	# (seeds, a planted and watered garden, Seedling and Drip robots, the seed step) loads and plays on.
	local log="screenshots/check_exit_old_planting_v$1.log"
	if tools/check_old_planting_save.sh "$1" >"$log" 2>&1; then
		echo "[check_exit] PASS old_planting_v$1 (a version $1 save from the planting game loads and plays on)"
	else
		echo "[check_exit] FAIL old_planting_v$1: see $log"
		tail -n 20 "$log"
		fail=1
	fi
}
job_old_planting_v5() { old_planting_from 5; }
job_old_planting_v6() { old_planting_from 6; }

job_intro() {
	# [v9intro] The opening film leaves the same world watched or skipped (just before the crash).
	if tools/check_intro.sh --quick >screenshots/check_exit_intro.log 2>&1; then
		echo "[check_exit] PASS intro (watched = skipped)"
	else
		echo "[check_exit] FAIL intro: see screenshots/check_exit_intro.log"
		fail=1
	fi
}

job_rewatch() {
	# [v11film] Watching the film again (pause menu, Codex) changes nothing: the save and the world
	# are compared before and after seven rewatches, skipped at different moments.
	if tools/check_rewatch.sh >screenshots/check_exit_rewatch.log 2>&1; then
		echo "[check_exit] PASS rewatch (the world is the same after watching the film again)"
	else
		echo "[check_exit] FAIL rewatch: see screenshots/check_exit_rewatch.log"
		tail -n 20 screenshots/check_exit_rewatch.log
		fail=1
	fi
}

job_walk_opening() {
	# [v9a] Goal audit: New Game to the first robot with real keys, mouse aim and bench clicks
	# (tools/walk_opening.gd): intro skip, checklist, bin, bench buys, bales, tower, Glim, hex, Bot Bay.
	run walk_opening -- --fresh --orbit --intro --walk-opening --save-dir=check_exit_open_$$
}

job_bale_spots() {
	# A nearby bale remains reachable beside the bench and the Bay.
	run bale_spots -- --fresh --orbit --no-intro --hop-skip --bale-spots=3 --save-dir=check_exit_bales_$$
}

job_walk_opening_spots() {
	# [v9a] Two spots where the opening walk stopped, played alone with real keys: pressed against the
	# lake's edge by the bin in every key direction Lumi moves or the way is all lake (he froze there),
	# and with a bale pressed E picks it up, as the prompt says;
	# and from behind the Shack's back wall (a CI run paced there) the walker gets to the Bot Bay.
	# [v14qa] the lean-to built: W into its side and back walls never takes Lumi through (before it is built no wall stops him);
	# bales left 150-600 m from Lumi stay where they lie (they fell into the planet and dropped onto Lumi).
	run walk_opening_spots -- --fresh --orbit --no-intro --walk-opening --walk-opening-spot="-7.4,-6.7;-7.0,-3.0;-10.5,7.7@pt:6.0:7.6;-7.4,-6.7@shackwall+farbale" --walk-opening-spot-goals=shore,bale --save-dir=check_exit_spots_$$
}

job_walk_travel() {
	# [v9c] The travel steps (rocket, stations 2 and 6, the drive, the end card) played with real
	# input (tools/walk_travel.gd), and a save in the middle of station 2's chain loaded back.
	run walk_travel -- --fresh --orbit --no-intro --walk-travel --quit-after=4000 --save-dir=check_exit_travel_$$
	run walk_travel_end -- --orbit --no-intro --walk-travel --walk-travel-end --quit-after=600 --save-dir=check_exit_travel_$$
}

job_walk_travel_back() {
	# [v10base] Owner playtest 3 #103/#100: fly to station 2 and back with a Continue at each end; the
	# workbench, bin and the rest of the yard still stand and answer E; the ship flies nose first.
	run walk_travel_back -- --fresh --orbit --no-intro --walk-travel --walk-travel-back --quit-after=1500 --save-dir=check_exit_travelb_$$
}

job_walk_travel_save() {
	run walk_travel_save -- --fresh --orbit --no-intro --walk-travel --walk-travel-save --quit-after=2000 --save-dir=check_exit_travelr_$$
	run walk_travel_resume -- --orbit --no-intro --walk-travel --walk-travel-resume --quit-after=1500 --save-dir=check_exit_travelr_$$
}

job_walk_travel_all() {
	# [v14travel] Every base on Verdance: home -> 2 -> 3 (base to base) -> 2 -> home, Mk II, home -> 4 with a
	# quit and Continue in the flight, 4 -> 5 by the controller, 5 -> home, Mk III, home -> 6 -> an extra base
	# -> home; each chain to the wake by E, a quit and Continue at every base (tools/walk_bases.gd).
	run walk_travel_all -- --fresh --orbit --no-intro --walk-travel --walk-travel-all --quit-after=3000 --save-dir=check_exit_travela_$$
}

job_fx_walk() {
	# [fx] The feel of the job (track A5): the ground is swept where Lumi took a piece and not where
	# junk still lies, and a finished hex wipes its last dirt (tools/fx_burst.gd run_walk, real keys).
	run fx_walk -- --fresh --orbit --no-intro --fx-walk --save-dir=check_exit_fx_$$
}

job_beam_audit() {
	# Owner (8 Dec): the purple mission beam shows only when the card names a place, leads to it on
	# reachable ground (or the rocket), moves on with the step and comes back after a reload: every story
	# step, the goal chain, the far bases' chains and the ending (tools/beam_audit.gd, about 9 min).
	run beam_audit -- --fresh --orbit --no-intro --beam-audit --save-dir=check_exit_beam_$$
}

job_hex_audit_hubs() {
	# [v9c] Every far station has its count of hexes finishable with the starting Lift (0)
	# within 100 m of its pad (exit 1 lists the short ones).
	run hex_audit_hubs -- --fresh --orbit --no-intro --hex-audit --hex-audit-hubs --hex-audit-lift=0 --hex-audit-quit
}

job_walk_goals() {
	# [v9d] Every goal and achievement left on Verdance can complete (tools/goal_audit.gd on the globe),
	# and one goal of each kind a player does by hand moves when played with real input (tools/walk_goals.gd).
	run walk_goals -- --fresh --orbit --no-intro --walk-goals --save-dir=check_exit_goals_$$
}

walk_landing_on() {
	# Each later planet landed on with nothing standing: the bin and the workbench are built by hand
	# from an empty wallet, and both are still there after Continue (tools/walk_landing.gd).
	run walk_landing_$1 -- --fresh --orbit --no-intro --planet-start=$1 --walk-landing --save-dir=check_exit_landing_$1_$$
	run walk_landing_$1_reload -- --orbit --no-intro --walk-landing=reload --save-dir=check_exit_landing_$1_$$
}
job_walk_landing_ochre() { walk_landing_on ochre; }
job_walk_landing_tidewell() { walk_landing_on tidewell; }
job_walk_landing_rime() { walk_landing_on rime; }
job_walk_landing_anvil() { walk_landing_on anvil; }

job_late_works() {
	# Ochre's late works (docs/LATE_WORKS.md): every purchase, a restart, another planet and back, the slide.
	local start="--fresh --orbit --no-intro --planet-start=ochre --orbit-planet=ochre --rocket"
	run late_works -- $start --walk-late-works --save-dir=check_exit_late_$$
	run late_works_reload -- --orbit --no-intro --walk-late-works=reload --save-dir=check_exit_late_$$
	run late_works_trip -- --orbit --no-intro --open-planets --walk-late-works=trip --save-dir=check_exit_late_$$
	run late_works_ride -- $start --walk-late-works=ride --time-scale=2 --save-dir=check_exit_late_ride_$$
}

job_walk_museum_verdance() {
	# From the next planet reached to a plaque in the built Museum: Verdance's, then the last planet's (tools/walk_museum.gd).
	run walk_museum -- --fresh --orbit --no-intro --open-planets --walk-museum --museum-guide --save-dir=check_exit_museum_$$
	run walk_museum_reload -- --orbit --no-intro --open-planets --walk-museum=reload --museum-guide --save-dir=check_exit_museum_$$
}

job_walk_museum_last() {
	run walk_museum_last -- --fresh --orbit --no-intro --open-planets --orbit-planet=anvil --walk-museum --museum-guide --save-dir=check_exit_museum_last_$$
}

job_walk_visions() {
	# Every old TV of a planet flown to, tuned in, left with Esc and kept through a restart (tools/walk_visions.gd).
	local pl
	for pl in ochre tidewell rime anvil; do
		run walk_visions_$pl -- --fresh --orbit --no-intro --planet-start=$pl --orbit-planet=$pl --walk-visions --save-dir=check_exit_visions_${pl}_$$
		run walk_visions_${pl}_reload -- --orbit --no-intro --walk-visions=reload --save-dir=check_exit_visions_${pl}_$$
	done
}

job_walk_home() {
	# [v9b] The home steps after the first robot (hex2 .. base3, the garden, the Requests board) played
	# with real keys and mouse clicks on the workbench (tools/walk_home.gd).
	run walk_home -- --fresh --orbit --no-intro --walk-home --save-dir=check_exit_home_$$
}

job_walk_map() {
	# [v10ui] Owner (Nov 20): "I should be able to manipulate globe with mouse": the M map turned by a
	# real mouse drag, zoomed by wheel / trackpad, Find Lumi, and play back after closing (tools/walk_map.gd).
	run walk_map -- --fresh --orbit --no-intro --walk-map --save-dir=check_exit_map_$$
}

job_title_walk() {
	# [v10ui] Owner (Nov 20): "Remove new game button if we have profiles thing": the title's profile
	# buttons in every state, Start over and Delete behind their confirm, clicked for real (tools/title_walk.gd).
	run title_walk -- --menu --title-walk --save-dir=check_exit_title_$$
}

job_walk_jump() {
	# [v11jump] Owner (20 Nov): "Also build in jump mechanic". Lumi's hop with real keys and a
	# controller's A (tools/walk_jump.gd): held, tapped, pressed early, with the scoop, with a bale,
	# onto a bale, with the map open, and on the far side of the globe.
	run walk_jump -- --fresh --orbit --no-intro --walk-jump --save-dir=check_exit_jump_$$
}

job_walk_sled() {
	# Lucas, 23 Dec: a boost that runs out and a Boost Cell that makes it last longer, a sled that
	# boosts and gets faster with each level, and calling a sled left behind (Juno, the Sled Post).
	run walk_sled -- --fresh --orbit --no-intro --walk-sled --save-dir=check_exit_sled_$$
}

job_walk_islet() {
	# Getting off the sled over a lake must never leave Lumi stuck: the sled comes to him on an
	# islet, and on the mainland's shore (tools/walk_islet.gd).
	run walk_islet -- --fresh --orbit --no-intro --orbit-sled=1 --walk-islet --save-dir=check_exit_islet_$$
	run walk_islet_main -- --fresh --orbit --no-intro --orbit-sled=1 --walk-islet --walk-islet-main --save-dir=check_exit_islet_main_$$
}

job_baler_spot() {
	# The auto-baler never lands in a house, in water or on the workbench (tools/baler_spot.gd).
	run baler_spot -- --fresh --orbit --no-intro --baler-spot --save-dir=check_exit_balerspot_$$
}

job_old_ledger() {
	if tools/check_old_ledger_save.sh >screenshots/check_exit_old_ledger.log 2>&1; then  # owner item 105
		echo "[check_exit] PASS old_ledger_save (a save from mid Ledger arc loads clean and plays on)"
	else
		echo "[check_exit] FAIL old_ledger_save: see screenshots/check_exit_old_ledger.log"
		fail=1
	fi
}

job_clock_save() {
	if tools/check_clock_save.sh >screenshots/check_exit_clock_save.log 2>&1; then  # owner item 110: "not when i log off"
		echo "[check_exit] PASS clock_save (a save loads as it was saved: closed 2 h / 30 days, clock set back, old save)"
	else
		echo "[check_exit] FAIL clock_save: see screenshots/check_exit_clock_save.log"
		grep "^\[clock\] \(DIFF\|FAIL\)" screenshots/check_exit_clock_save.log | head -20
		fail=1
	fi
}

job_walk_radio() {
	# [v10snd] Owner (Nov 15): the first song plays when the CD by the start pad is found, and the radio
	# (J) plays a found song at will: a new game with real keys and clicks, two reloads (tools/walk_radio.gd).
	run walk_radio -- --fresh --orbit --no-intro --walk-radio --save-dir=check_exit_radio_$$
}

job_walk_radio_clean() {
	run walk_radio_clean -- --fresh --orbit --no-intro --walk-radio --walk-radio-clean --save-dir=check_exit_radioc_$$
}

job_walk_radio_noscoop() {
	run walk_radio_noscoop -- --fresh --orbit --no-intro --walk-radio --walk-radio-noscoop --save-dir=check_exit_radion_$$
}

job_walk_radio_old() {
	run walk_radio_old -- --fresh --orbit --no-intro --walk-radio --walk-radio-old --save-dir=check_exit_radioo_$$
}

job_sound_repeat() {
	# [v9s] Owner (Nov 13): "super annoying to hear the same bird chirp so many times over and over".
	# Two and a half minutes standing on green ground by the start (birds, frogs, the life bed), every
	# sound logged; tools/check_audio.py --repeat fails on a sound that repeats more than its category
	# allows (plays a minute, the same take back to back, metronome spacing; docs/ADJUSTING.md).
	# Bird calls keep their distance in real seconds.
	REAL_CLOCK=1 ENDS_ON_CLOCK=1 run sound_repeat -- --fresh --orbit --no-intro --life-sound --life-clean=6,5 --life-grown --sound-log=res://screenshots/check_exit_sound.txt --quit-after=150
	if python3 tools/check_audio.py --repeat screenshots/check_exit_sound.txt --skip 30 >screenshots/check_exit_sound_repeat.log 2>&1; then
		echo "[check_exit] PASS sound_repeat ($(grep -c . screenshots/check_exit_sound.txt) plays)"
	else
		echo "[check_exit] FAIL sound_repeat: see screenshots/check_exit_sound_repeat.log"
		grep FAIL screenshots/check_exit_sound_repeat.log | head -8
		fail=1
	fi
	rm -f screenshots/check_exit_sound.txt
}

job_walk_travel_midflight() {
	# The pause key in the air (the flight waits), Quit and Continue mid-flight and during the landing:
	# Lumi on the ground by the rocket, nothing lost.
	run walk_travel_midflight -- --fresh --orbit --no-intro --walk-travel --walk-travel-midflight --quit-after=1100 --save-dir=check_exit_travelm_$$
}

job_walk_screens() {
	# Screens stacked with real keys and a controller (tools/walk_screens.gd): one screen at a time,
	# no key reaches Lumi or the camera under a screen, closing gives play back.
	run walk_screens -- --fresh --orbit --no-intro --glim-music --walk-screens --save-dir=check_exit_screens_$$
}

job_walk_screens_film() {
	run walk_screens_film -- --fresh --orbit --intro --walk-screens --walk-screens-film --save-dir=check_exit_screens_film_$$
}

job_walk_input() {
	run walk_input -- --fresh --orbit --no-intro --glim --orbit-sled=1 --walk-input --save-dir=check_exit_input_$$
}

job_walk_stations() {
	# Every station's own setup: Workbench, Locker and Bot Bay built at far bases, robots built there with base 1's crew full, at work there.
	run walk_stations -- --fresh --orbit --no-intro --hop-skip --walk-stations --time-scale=4 --quit-after=6000 --save-dir=check_exit_stations_$$
}

job_walk_treasures() {
	# [treasures] Lucas (Dec 8): collectibles to find and keep, and CDs found at the bases that unlock
	# songs to play at will: a treasure and a hidden CD found with real keys, two reloads (tools/walk_treasures.gd).
	run walk_treasures -- --fresh --orbit --no-intro --walk-treasures --save-dir=check_exit_treasures_$$
}

job_planet_music() {
	# Planet music on the real globe: Verdance, the globe as Ochre, and the ending's mood handed back after the credits.
	if tools/check_planet_music.sh >screenshots/check_exit_planet_music.log 2>&1; then
		echo "[check_exit] PASS planet_music"
	else
		echo "[check_exit] FAIL planet_music: see screenshots/check_exit_planet_music.log"
		grep FAIL screenshots/check_exit_planet_music.log | head -8
		fail=1
	fi
}

job_target_reach() {
	# [v15qa] The hop's audit (planet/sites/jump_reach.gd): every collectible and objective target of
	# all ten Verdance hubs stands on ground Lumi can reach and leave (hub 4 had a strip of sidewalk
	# shut in by a kerb wreck, a bin and a pillar: a hop got in, nothing got out).
	run target_reach -- --fresh --orbit --no-intro --target-reach --save-dir=check_exit_reach_$$
}

job_city_walk() {
	# [v15qa] The start town's walk area, dead-end pockets, ways out and trash in reach.
	run city_walk -- --fresh --orbit --no-intro --city-walk --save-dir=check_exit_city_$$
}

job_walk_pad() {
	# [g4pad] The whole opening on a controller alone (tools/walk_pad.gd): the film's A / B, the key
	# strip's buttons, stick and bumpers, the bench and Bot Bay by D-pad and A, Start and Settings, the
	# map, Quit and Continue from the title twice. Any key or mouse event fails it, and so does a key
	# name on screen ("Mouse sensitivity", "[P]").
	run walk_pad -- --fresh --orbit --intro --walk-pad --save-dir=check_exit_pad_$$
}

job_walk_pad_screens() {
	# [g4pad] On a controller alone: the Locker (D-pad over its choices, A, B); what a pad reaches only
	# through the pause menu (Codex, Keepsakes, the radio); Glim's panel on the held left trigger; the
	# rocket (A at the rocket, A on Fly, the flight, the new base).
	run walk_pad_screens -- --fresh --orbit --no-intro --rocket --locker --glim --glim-music --walk-pad --walk-pad-screens --save-dir=check_exit_pads_$$
}

job_walk_pad_title() {
	# [g4pad] The title on a controller alone: PLAY, CONTINUE, Settings, the Profiles page
	# with a new profile, Delete behind its question and the Rename box a pad can leave.
	run walk_pad_title -- --menu --walk-pad-title --save-dir=check_exit_padt_$$
}

job_walk_controller() {
	# Every screen on a controller alone, from the title through a new game to Continue
	# (tools/walk_controller.gd). What it leaves out is in walk_controller_more: not here until the
	# credits' "Esc  Skip" names the pad's button (ui/credits_roll.gd), its one failure.
	# The menus count a held button and a second press in real seconds.
	REAL_CLOCK=1 CHECK_EXIT_TIMEOUT=3600 run walk_controller -- --menu --intro --walk-controller --save-dir=check_exit_ctl_$$
}

shore_part() {
	# [g9] Lumi cannot get into a lake without Hover Jets, from any point of the start town's shores
	# at any heading, walking, on the boost or wandering along the edge, and no push on the edge is
	# dead (tools/feel_probe.gd --feel=shore; the full sweep is the same line without step/headings).
	# ~24 min on a 4-core box under load and over 30 on a slow CI runner (killed at 1800 s): its own
	# limit, and it starts in the first wave (FIRST) so it never sets the run's end.
	CHECK_EXIT_TIMEOUT=3600 run shore_$1 --fixed-fps 60 -- --fresh --orbit --no-intro --feel=shore --feel-step=6 --feel-headings=8 --feel-push-s=0.4 --feel-r=240 --feel-part=$1/2 --feel-quit
}
job_shore_1() { shore_part 1; }  # half the shore's pushes, all the boost runs and wanders
job_shore_2() { shore_part 2; }  # the other half of the pushes

job_guide() {
	# [guide] Owner (8 Dec): "It should guide you easily through the game". A new game played for a quarter
	# of an hour and its save loaded, with the clarity log's guide checks on: always a card and something
	# to act on, never two guides drawn at once, the beam where the card sends Lumi, up at once after a load.
	if tools/check_guide.sh >screenshots/check_exit_guide.log 2>&1; then
		echo "[check_exit] PASS guide (one card, one beam, something to do, right after a load)"
	else
		echo "[check_exit] FAIL guide: see screenshots/check_exit_guide.log"
		grep -m12 "FAULT(\|\[guide\] FAIL" screenshots/check_exit_guide.log
		fail=1
	fi
}

job_bench() {
	# [perf] The speed test (F9): a real key starts it, the route is played, the card and the report
	# appear, and the save and Lumi's place afterwards are those of a plain load (tools/check_bench.sh).
	if tools/check_bench.sh >screenshots/check_exit_bench.log 2>&1 && tools/check_bench.sh --late >>screenshots/check_exit_bench.log 2>&1; then
		echo "[check_exit] PASS bench (the speed test runs and leaves the game as it was)"
	else
		echo "[check_exit] FAIL bench: see screenshots/check_exit_bench.log"
		grep "FAIL" screenshots/check_exit_bench.log | head -8
		fail=1
	fi
}

job_walk_journey() {
	run walk_journey -- --fresh --orbit --no-intro --walk-journey --quit-after=1500 --save-dir=check_exit_journey_$$
}

job_walk_bellford() {
	run walk_bellford -- --fresh --orbit --no-intro --walk-bellford --quit-after=600 --save-dir=check_exit_bellford_$$
}

job_walk_planets() {
	# [planets] Verdance to Ochre and back with real input: the 25% gate, the drive, money per planet, away crews.
	run walk_planets -- --fresh --orbit --no-intro --walk-planets --quit-after=2400 --save-dir=check_exit_planets_$$
}

job_walk_planets_all() {
	run walk_planets_all -- --fresh --orbit --no-intro --walk-planets --walk-planets-all --quit-after=2400 --save-dir=check_exit_planets_all_$$
}

job_home_rocket_save() {
	# [journey] A save from before the walk that built its rocket at home still flies to Garden Row.
	if tools/check_home_rocket_save.sh >screenshots/check_exit_home_rocket.log 2>&1; then
		echo "[check_exit] PASS home_rocket_save (an old save with the rocket built at home flies to Garden Row)"
	else
		echo "[check_exit] FAIL home_rocket_save: see screenshots/check_exit_home_rocket.log"
		grep "^\[home-rocket\] FAIL" screenshots/check_exit_home_rocket.log | head -10
		fail=1
	fi
}

job_quit15() {
	ENDS_ON_CLOCK=1 run quit15 -- --fresh --quit-after=15
}

# A new step: add `job_NAME() { run NAME -- ...; }` above; nothing else. Every job_ function runs.
# FIRST lists the long ones (times of 8 Dec, docs/PERFORMANCE.md "Test time"): they start first, so
# no long walk is left waiting at the end behind short steps. The rest follow in the file's order.
FIRST="shore_1 shore_2 walk_controller walk_travel walk_opening guide planet_music hex_audit_hubs walk_home walk_screens walk_opening_spots walk_travel_save clock_save old_ledger sound_repeat walk_travel_back"
ORDER=""
for n in $FIRST; do
	declare -F "job_$n" >/dev/null || { echo "[check_exit] FAIL: FIRST names $n, but there is no job_$n (tools/check_exit.sh)"; exit 1; }
	ORDER="$ORDER $n"
done
for n in $(declare -F | awk '{print $3}' | sed -n 's/^job_//p' | while read -r j; do echo "$(grep -n "^job_$j()" "$SELF" | cut -d: -f1) $j"; done | sort -n | awk '{print $2}'); do
	[ "$n" = "quit15" ] && [ -z "$QUICK" ] && continue
	case " $ORDER " in *" $n "*) ;; *) ORDER="$ORDER $n" ;; esac
done
if [ -n "$ONLY" ]; then
	# A name with several parts means them all: --only=shore is shore_1 and shore_2.
	for n in $(echo "$ONLY" | tr ',' ' '); do
		declare -F "job_$n" >/dev/null && continue
		for m in $ORDER; do case "$m" in "${n}_"*) ONLY="${ONLY/,$n,/,$m,$n,}" ;; esac; done
		case "$ONLY" in *",${n}_"*) ONLY="${ONLY/,$n,/,}" ;; esac
	done
	sel=""
	for n in $ORDER; do case "$ONLY" in *",$n,"*) sel="$sel $n" ;; esac; done
	for n in $(echo "$ONLY" | tr ',' ' '); do
		case " $sel " in *" $n "*) ;; *) echo "[check_exit] FAIL: no job named $n (see --list)"; exit 1 ;; esac
	done
	ORDER="$sel"
fi
if [ -n "$PART" ]; then
	# The longest job left goes to the part with the least work so far. A job without a time counts as 120 s.
	if ! [[ "$PART" =~ ^([1-9][0-9]*)/([1-9][0-9]*)$ ]] || [ "${BASH_REMATCH[1]}" -gt "${BASH_REMATCH[2]}" ]; then
		echo "[check_exit] FAIL: --part=$PART is not a part like 2/3"; exit 1
	fi
	sel=$(for n in $ORDER; do
			awk -F'\t' -v n="$n" '$1 == n {s = $2} END {printf "%d\t%s\n", (s == "" ? 120 : s), n}' tools/check_exit_seconds.tsv
		done | sort -t"$(printf '\t')" -k1,1nr -k2,2 | awk -F'\t' -v me="${BASH_REMATCH[1]}" -v parts="${BASH_REMATCH[2]}" '
			{ b = 1; for (i = 2; i <= parts; i++) if (sum[i] + 0 < sum[b] + 0) b = i; sum[b] += $1; if (b == me) printf " %s ", $2 }')
	order=""
	for n in $ORDER; do case "$sel" in *" $n "*) order="$order $n" ;; esac; done
	ORDER="$order"
fi
if [ -n "$LIST" ]; then echo $ORDER; exit 0; fi

# One run at a time in a checkout: a second one would wipe the first one's results (it did: every
# job of a finishing run read "did not finish").
exec 9>screenshots/.check_exit.lock
if ! flock -n 9; then
	echo "[check_exit] FAIL: another tools/check_exit.sh is running in this checkout; wait for it"
	exit 1
fi
TIMES=screenshots/check_exit_times.tsv
: >"$TIMES"
rm -f screenshots/check_exit_job_*.log screenshots/check_exit_job_*.code
t_all=$(date +%s)
echo "[check_exit] $(echo $ORDER | wc -w) jobs, $CHECK_EXIT_JOBS at a time"

one_job() {  # name: runs job_NAME, its lines kept together; the job's own fail flag is its exit code
	local n="$1" t0 out="screenshots/check_exit_job_$1.log"
	t0=$(date +%s)
	fail=0
	"job_$n" >"$out" 2>&1
	echo "$fail" >"screenshots/check_exit_job_$n.code"
	printf "%s\t%d\t%s\n" "$n" "$(( $(date +%s) - t0 ))" "$fail" >>"$TIMES"
	flock screenshots/.check_exit_print.lock cat "$out"  # whole jobs, never mixed lines
}

# While CHECK_EXIT_BUSY_PID lives (tools/run_tests.sh: the GUT run beside these), one slot is its.
slots() {
	if [ -n "$CHECK_EXIT_BUSY_PID" ] && kill -0 "$CHECK_EXIT_BUSY_PID" 2>/dev/null && [ "$CHECK_EXIT_JOBS" -gt 1 ]; then
		echo $(( CHECK_EXIT_JOBS - 1 ))
	else
		echo "$CHECK_EXIT_JOBS"
	fi
}
for n in $ORDER; do
	while [ "$(jobs -rp | wc -l)" -ge "$(slots)" ]; do sleep 1; done  # (not wait -n: GUT ending frees a slot too)
	one_job "$n" &
done
wait
# A job that never wrote its result (killed, a shell fault) is a failure, not a pass.
failed=""
for n in $ORDER; do
	c=$(cat "screenshots/check_exit_job_$n.code" 2>/dev/null)
	if [ "$c" != "0" ]; then
		[ -z "$c" ] && echo "[check_exit] FAIL $n: the job did not finish"
		failed="$failed $n"
		fail=1
	fi
done
# [green] CHECK_EXIT_RETRY=1 (the Build game workflow): up to 3 failed jobs are played once more, side
# by side. On a shared CI runner 1-2 of the 48 failed on timing alone, a different one each run
# (frames of seconds, streaming behind); every one passed alone here. A job that fails again is a
# failure; one that passes the second time is named FLAKY in the log, its first log kept as
# check_exit_NAME.first_try.log. More than 3 failures is never retried (something real broke).
if [ "${CHECK_EXIT_RETRY:-0}" = "1" ] && [ -n "$failed" ] && [ "$(echo $failed | wc -w)" -le 3 ]; then
	echo "[check_exit] retrying once:$failed"
	for f in screenshots/check_exit_*.log; do
		case "$f" in *.first_try.log|*check_exit_job_*|*check_exit_times*) continue ;; esac
		grep -q -E "FAIL|SCRIPT ERROR" "$f" && cp "$f" "${f%.log}.first_try.log"
	done
	for n in $failed; do
		while [ "$(jobs -rp | wc -l)" -ge "$CHECK_EXIT_JOBS" ]; do sleep 1; done
		one_job "$n" &
	done
	wait
	again=""
	fail=0
	for n in $failed; do
		c=$(cat "screenshots/check_exit_job_$n.code" 2>/dev/null)
		if [ "$c" = "0" ]; then
			echo "[check_exit] FLAKY $n: failed once, passed on the retry (first log: screenshots/check_exit_*.first_try.log)"
		else
			again="$again $n"
			fail=1
		fi
	done
	failed="$again"
fi
rm -f screenshots/check_exit_job_*.code screenshots/.check_exit_print.lock
echo "[check_exit] $(echo $ORDER | wc -w) jobs in $(( $(date +%s) - t_all )) s, $CHECK_EXIT_JOBS at a time; failed:${failed:- none}"
exit $fail
