#!/bin/bash
# Records the final trailer, clip and screenshots on a Mac with a graphics card, 1920x1080 at 60 a second.
# The full recipe, and what to look at afterwards: docs/steam/RECORDING.md. Nothing is uploaded.
#
#   GODOT=/path/to/Godot.app/Contents/MacOS/Godot tools/trailer/record_mac.sh OUT PART [PART ...]
#
# OUT    a folder outside the repo. Everything is written there.
# PART   check                                      only the checks, films nothing
#        verdance_start verdance_green planets gameplay
#        stills_start stills_earned stills_green stills_planets
#        mix edit clip                              sound, trailer film, gameplay clip
#        film (the first four), stills (the next four), all (everything, in this order)
# Settings from outside:
#   PF=/mnt/project-files   a copy of the project files: whole-game/ and trailer/
#   ONLY=pile,bale          only these takes, to film a few again
#   DRY=1                   print the game commands, film nothing
#   PY=python3              a Python with Pillow and numpy (for edit, clip, mix)
#   DRIVER=                 empty: the project's own choice, Metal. "vulkan" to compare
#   CRF=17  RANGE=20:28     quality of the film (lower is better); only these seconds of it
#   CLIP_AUDIO=x.wav        sound for the clip (without it the clip is silent)
#   TIMEOUT=7200 MIN_GB=15  seconds one start may take; free disk space asked for
#
# The game runs with HOME set to OUT/home. On a Mac Godot builds its user folder from HOME alone, so the
# player's own saves and settings are out of reach. An empty test project proves that before each filming.
# Written for bash 3.2, the one macOS has.
set -eu

die() { echo "FAIL: $*" >&2; exit 1; }
say() { echo "[record] $*"; }

[ $# -ge 2 ] || { sed -n '2,25p' "$0"; exit 2; }
repo="$(cd "$(dirname "$0")/../.." && pwd -P)"
case "$1" in /*) ;; *) die "OUT must be a full path, not '$1'" ;; esac
# Looked at before it is made, so a wrong path leaves nothing behind.
case "$1/" in "$repo"/*) die "OUT is inside the repo. Choose a folder outside git." ;; esac
mkdir -p "$1"; out="$(cd "$1" && pwd -P)"; shift
case "$out/" in
	"$repo"/*) die "OUT is inside the repo. Choose a folder outside git." ;;
	*"/app_userdata/"*) die "OUT is inside Godot's user folder. Choose another." ;;
esac

PF="${PF:-/mnt/project-files}"; ONLY="${ONLY:-}"; DRY="${DRY:-}"; PY="${PY:-python3}"; DRIVER="${DRIVER:-}"
CRF="${CRF:-17}"; RANGE="${RANGE:-}"; CLIP_AUDIO="${CLIP_AUDIO:-}"; TIMEOUT="${TIMEOUT:-7200}"; MIN_GB="${MIN_GB:-15}"
FPS=60; SIZE=1920x1080; SAVE_NAME=trailerfilm
takes="$repo/tools/trailer/takes"; cut="$repo/tools/trailer/edit.json"
home="$out/home"; film="$out/film"; logs="$out/logs"; work="$out/work"; final="$out/final"
mkdir -p "$home" "$film" "$logs" "$work" "$final"
user_dir=""   # the game's user folder inside $home, found by isolated()
child=""
stop_child() { if [ -n "$child" ]; then kill "$child" 2>/dev/null || true; fi; }
trap 'stop_child' EXIT
trap 'exit 130' INT TERM HUP

# --- small jobs for Python: only its own library ---
helper() {
	"$PY" - "$@" <<'PYEND'
import json, pathlib, struct, sys

job, args = sys.argv[1], sys.argv[2:]


def takes_of(path, only):
    want = [x for x in only.split(",") if x]
    return [t for t in json.load(open(path))["takes"] if not want or t["id"] in want]


def size(path):
    b = path.read_bytes()
    i = 2
    while i + 9 < len(b):
        if b[i] != 0xFF:
            i += 1
            continue
        if 0xC0 <= b[i + 1] <= 0xCF and b[i + 1] not in (0xC4, 0xC8, 0xCC):
            return "%dx%d" % struct.unpack(">HH", b[i + 5:i + 9])[::-1]
        i += 2 + struct.unpack(">H", b[i + 2:i + 4])[0]
    return "unreadable"


if job == "ids":  # FILE ENDING ONLY: the take ids that end so, with commas
    print(",".join(t["id"] for t in takes_of(args[0], args[2]) if t["id"].endswith(args[1])))
elif job == "count":  # FILE ONLY MODE FPS CUT DIR SIZE: did every picture arrive? The sums are director.gd's.
    path, only, mode, fps, cut, folder, want_size = args
    fps = float(fps)
    used = {}
    for c in json.load(open(cut))["shots"]:
        a = float(c.get("in", 0))
        b = a + (float(c["until"]) - float(c["at"])) * float(c.get("speed", 1)) + 0.1
        had = used.get(c["take"], (a, b))
        used[c["take"]] = (min(a, had[0]), max(b, had[1]))
    bad = 0
    for t in takes_of(path, only):
        frames = int(float(t["secs"]) * fps + 0.5)
        if mode == "cut":
            a, b = used.get(t["id"], (-2, -1))
            need = sum(1 for f in range(frames) if a - 0.001 <= f / fps <= b)
            if t["id"] not in used:
                print("[record] %s: not in the cut, no pictures" % t["id"])
                continue
        else:
            need = frames if mode == "all" else min(frames, int(mode))
        pics = sorted((pathlib.Path(folder) / t["id"]).glob("*.jpg"))
        sizes = {size(p) for p in (pics[:1] + pics[-1:])}
        ok = len(pics) == need and sizes == {want_size}
        bad += not ok
        print("[record] %s: %d of %d pictures, %s, %.0f MB%s" % (t["id"], len(pics), need, "/".join(sorted(sizes)) or "-",
              sum(p.stat().st_size for p in pics) / 1e6, "" if ok else "   <-- WRONG"))
    sys.exit(1 if bad else 0)
elif job == "paths":  # IN OUT PF: the same file, with the project files where they are on this computer
    text = pathlib.Path(args[0]).read_text()
    if "audio/songs/" in text:
        sys.exit("FAIL: %s uses a file from audio/songs. Seven of those may not be used." % args[0])

    def move(v):
        if isinstance(v, dict):
            return {k: move(x) for k, x in v.items()}
        if isinstance(v, list):
            return [move(x) for x in v]
        old = "/mnt/project-files/"
        return args[2].rstrip("/") + "/" + v[len(old):] if isinstance(v, str) and v.startswith(old) else v
    pathlib.Path(args[1]).write_text(json.dumps(move(json.loads(text)), indent=1))
elif job == "clip":  # TAKES OUT ONLY: the takes one after the other, uncut
    at, shots = 0.0, []
    for t in takes_of(args[0], args[2]):
        shots.append({"take": t["id"], "at": at, "until": at + float(t["secs"]), "in": 0})
        at += float(t["secs"])
    pathlib.Path(args[1]).write_text(json.dumps({"seconds": at, "shots": shots}, indent=1))
PYEND
}

# --- safety ---
# An empty project with another name says where Godot puts its user folder. It cannot touch the game's.
isolated() {
	[ -z "$user_dir" ] || return 0
	local p="$work/probe" said
	mkdir -p "$p"
	printf 'config_version=5\n\n[application]\n\nconfig/name="GreenfallFilmProbe"\n' > "$p/project.godot"
	printf 'extends SceneTree\n\n\nfunc _init() -> void:\n\tprint("USERDIR=" + OS.get_user_data_dir())\n\tquit()\n' > "$p/probe.gd"
	env -u XDG_DATA_HOME -u XDG_CONFIG_HOME -u XDG_CACHE_HOME HOME="$home" "$GODOT" --headless --path "$p" -s probe.gd > "$logs/probe.log" 2>&1 || true
	said="$(sed -n 's/^USERDIR=//p' "$logs/probe.log" | head -1)"
	case "$said" in
		"$home"/*/GreenfallFilmProbe) ;;
		*) die "the save folder is not isolated. Godot said '$said', it should start with '$home'. See $logs/probe.log" ;;
	esac
	user_dir="$(dirname "$said")/Greenfall"
	say "the game will write to $user_dir"
}

# A list of the player's own saves and settings, only read, to show afterwards that nothing changed.
own_files() {
	local d="$HOME/Library/Application Support/Godot/app_userdata/Greenfall"
	[ -d "$d" ] || { echo "no save folder of the player here"; return 0; }
	find "$d" -type f \( -path '*/saves*' -o -name '*.cfg' \) -exec cksum {} + | sort
}

ready() {
	[ -n "${GODOT:-}" ] || die "set GODOT to the Godot program (see AGENTS.md)"
	[ -x "$GODOT" ] || die "GODOT is not a program: $GODOT"
	case "$("$GODOT" --version 2>/dev/null | tail -1)" in 4.7.2*) ;; *) die "GODOT is not version 4.7.2" ;; esac
	[ -d "$repo/.godot/imported" ] || die "not imported yet. Run: \"\$GODOT\" --headless --path \"$repo\" --import"
	command -v "$PY" > /dev/null || die "no Python: $PY"
	local gb
	gb="$(df -Pk "$out" | awk 'NR==2 {print int($4 / 1048576)}')"
	[ "$gb" -ge "$MIN_GB" ] || die "only $gb GB free in $out, wanted $MIN_GB"
	isolated
}

# A fresh copy of a save: every run writes to it.
unpack() {
	local zip="$PF/$1" to="$user_dir/saves_${SAVE_NAME}_round" tmp="$work/unzip"
	[ -f "$zip" ] || die "no save: $zip (set PF)"
	case "$to" in "$home"/*) ;; *) die "will not unpack to $to" ;; esac
	rm -rf "$tmp" "$to"
	mkdir -p "$tmp" "$user_dir"
	unzip -q "$zip" -d "$tmp"
	[ -f "$tmp/saves_whole_round/p1/profile.save" ] || die "$zip does not hold saves_whole_round/p1/profile.save"
	mv "$tmp/saves_whole_round" "$to"
}

# shoot NAME PART TAKES SAVE WORLD MODE ONLY
#   SAVE fresh, or a zip under PF.  MODE cut (only what edit.json shows), all, or a number of stills
shoot() {
	local name="$1" part="$2" file="$takes/$3" save="$4" world="$5" mode="$6" only="$7"
	local to="$film/$part" log="$logs/$1.log" id stamp n=0 bad=0
	[ -f "$file" ] || die "no take file: $file"
	id="$(helper ids "$file" "" "$only")"
	[ -n "$id" ] || die "$3 has none of these takes: $only"
	set -- --path "$repo" --resolution "$SIZE" --fixed-fps "$FPS" --audio-driver Dummy
	[ -z "$DRIVER" ] || set -- "$@" --rendering-driver "$DRIVER"
	set -- "$@" -s tools/trailer/director.gd -- --orbit --no-intro --no-steam --locale=en --quality=3
	if [ "$save" = fresh ]; then set -- "$@" --fresh; else set -- "$@" "--save-dir=$SAVE_NAME" "--world=$world"; fi
	set -- "$@" "--trailer=$file" "--trailer-out=$to" "--trailer-fps=$FPS"
	[ -z "$only" ] || set -- "$@" "--trailer-only=$only"
	case "$mode" in
		cut) set -- "$@" "--trailer-edit=$cut" ;;
		all) ;;
		*) set -- "$@" "--trailer-stills=$mode" ;;
	esac
	if [ -n "$DRY" ]; then
		[ "$save" = fresh ] || echo "# unpack $save as saves_${SAVE_NAME}_round"
		printf 'HOME=%q %q' "$home" "${GODOT:-GODOT}"; printf ' %q' "$@"; echo
		return 0
	fi
	ready
	[ "$save" = fresh ] || unpack "$save"
	# Pictures of an earlier try would mix with the new ones.
	stamp="$(date +%Y%m%d_%H%M%S)_$name"
	for id in $(echo "$id" | tr ',' ' '); do
		[ ! -d "$to/$id" ] || { mkdir -p "$out/old/$stamp"; mv "$to/$id" "$out/old/$stamp/"; }
	done
	mkdir -p "$to"
	own_files > "$logs/own_before.txt"
	say "$name: filming. Keep the game window in view and leave it alone. Log: $log"
	# exec: the number in $child is then the game's own, so stopping it stops the game and not only a shell.
	(exec env -u XDG_DATA_HOME -u XDG_CONFIG_HOME -u XDG_CACHE_HOME HOME="$home" "$GODOT" "$@") > "$log" 2>&1 &
	child=$!
	if command -v caffeinate > /dev/null; then caffeinate -dims -w "$child" & fi
	while kill -0 "$child" 2>/dev/null; do
		sleep 1; n=$((n + 1))
		if [ $((n % 60)) -eq 0 ]; then say "$name: $((n / 60)) min, $(find "$to" -name '*.jpg' | wc -l | tr -d ' ') pictures"; fi
		if [ "$n" -ge "$TIMEOUT" ]; then kill -9 "$child" 2>/dev/null || true; child=""; die "$name: stopped after $TIMEOUT s. See $log"; fi
	done
	wait "$child" || true   # director.gd ends itself hard, so the exit code says nothing
	child=""
	own_files > "$logs/own_after.txt"
	cmp -s "$logs/own_before.txt" "$logs/own_after.txt" || die "$name: the player's own saves or settings changed meanwhile. Was the game open? Compare $logs/own_before.txt and own_after.txt"
	grep -aE '\[trailer\]|SCRIPT ERROR|Parse Error|Using Device' "$log" | head -60 || true
	grep -aq '\[trailer\] done' "$log" || die "$name: the filming did not finish. See $log"
	grep -aq 'Forward+' "$log" || die "$name: not drawn with Forward+. See the first lines of $log"
	if grep -aqE 'SCRIPT ERROR|Parse Error' "$log"; then say "$name: script errors, read $log"; fi
	helper count "$file" "$only" "$mode" "$FPS" "$cut" "$to" "$SIZE" || bad=1
	[ "$bad" -eq 0 ] || die "$name: pictures are missing or have the wrong size"
}

ENDING=whole-game/ending_save.zip
OCHRE=whole-game/landing_saves/1_ochre.zip

# One start per planet. The ids come from the file, so a take that is added or renamed is found.
each_planet() {  # PART TAKES MODE
	local w ids any=""
	for w in 1:ochre 2:tidewell 3:rime 4:anvil; do
		ids="$(helper ids "$takes/$2" "_${w#*:}" "$ONLY")"
		[ -n "$ids" ] || { say "$1: no take for ${w#*:}"; continue; }
		any=1
		shoot "$1_${w#*:}" "$1" "$2" "$ENDING" "${w%%:*}" "$3" "$ids"
	done
	[ -n "$any" ] || die "$1: nothing to film"
}

do_mix() {
	helper paths "$repo/tools/trailer/sound_events.json" "$work/sound_events.json" "$PF"
	"$PY" "$repo/tools/trailer/mix_audio.py" --music "$PF/trailer/audio/music.wav" --events "$work/sound_events.json" \
		--seconds "$(helper_seconds "$cut")" --out "$work/trailer_mix.wav"
}
helper_seconds() { "$PY" -c 'import json,sys; print(json.load(open(sys.argv[1]))["seconds"])' "$1"; }

# encode EDIT AUDIO OUT FOLDER...
encode() {
	local edit="$1" audio="$2" to="$3" rate; shift 3
	[ -z "$RANGE" ] || to="$work/preview_$(basename "$to")"   # a part never replaces the whole film
	set -- --takes "$@" --edit "$edit" --size "$SIZE" --fps "$FPS" --takes-fps "$FPS" --crf "$CRF" --out "$to"
	[ -z "$audio" ] || set -- "$@" --audio "$audio"
	[ -z "$RANGE" ] || set -- "$@" --range "$RANGE"
	"$PY" "$repo/tools/trailer/edit.py" "$@" --sheet "${to%.mp4}_sheet.jpg" | tee "$logs/edit.log"
	grep -q 'missing takes: none' "$logs/edit.log" || die "takes are missing, the film shows grey cards"
	ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate,bit_rate,sample_rate,channels -of default=nw=1 "$to"
	rate="$(ffprobe -v error -select_streams v:0 -show_entries stream=bit_rate -of default=nw=1:nk=1 "$to")"
	[ "$rate" -ge 5000000 ] || [ -n "$RANGE" ] || die "only $((rate / 1000)) kbps, Steam asks for 5000 or more. Run again with a lower CRF than $CRF"
	say "$((rate / 1000)) kbps: $to"
}

run() {
	case "$1" in
		check) ready; say "ready to film" ;;
		verdance_start) shoot "$1" "$1" verdance_start.json fresh "" cut "$ONLY" ;;
		verdance_green) shoot "$1" "$1" verdance_green.json "$ENDING" 0 cut "$ONLY" ;;
		planets) each_planet "$1" planets.json cut ;;
		gameplay) shoot "$1" "$1" gameplay.json fresh "" all "$ONLY" ;;
		stills_start) shoot "$1" "$1" stills_start.json fresh "" 3 "$ONLY" ;;
		stills_earned) shoot "$1" "$1" stills_earned.json "$OCHRE" 0 1 "$ONLY" ;;
		stills_green) shoot "$1" "$1" stills_green.json "$ENDING" 0 2 "$ONLY" ;;
		stills_planets) each_planet "$1" stills_planets.json 1 ;;
		mix) [ -n "$DRY" ] || do_mix ;;
		edit)
			[ -z "$DRY" ] || return 0
			[ -f "$work/trailer_mix.wav" ] || do_mix
			helper paths "$cut" "$work/edit.json" "$PF"
			encode "$work/edit.json" "$work/trailer_mix.wav" "$final/greenfall_trailer_1080p60.mp4" \
				"$film/verdance_start" "$film/verdance_green" "$film/planets" "$film/stills_earned" ;;
		clip)
			[ -z "$DRY" ] || return 0
			helper clip "$takes/gameplay.json" "$work/clip.json" "$ONLY"
			encode "$work/clip.json" "$CLIP_AUDIO" "$final/greenfall_clip_1080p60.mp4" "$film/gameplay" ;;
		film) for q in verdance_start verdance_green planets gameplay; do run "$q"; done ;;
		stills) for q in stills_start stills_earned stills_green stills_planets; do run "$q"; done ;;
		all) for r in film stills mix edit clip; do run "$r"; done ;;
	esac
}

# All names are checked first: a typing error should not show after an hour of filming.
for part in "$@"; do
	case "$part" in
		check|verdance_start|verdance_green|planets|gameplay|stills_start|stills_earned|stills_green|stills_planets|mix|edit|clip|film|stills|all) ;;
		*) die "no such part: $part" ;;
	esac
done
for part in "$@"; do run "$part"; done
say "done: $out"
