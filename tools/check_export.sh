#!/bin/bash
# Release check: exports the game for this computer (a Mac or Windows with Git Bash), starts it
# without a window and fails on any script error.
# The exported game reads scripts more strictly than the editor the tests run in, so run this
# before handing out any build. usage: tools/check_export.sh GODOT [OUT_FOLDER]
# On Windows, GAME=folder starts the Greenfall.exe in that folder and exports nothing.
set -eu
godot="$1"; repo="$(cd "$(dirname "$0")/.." && pwd)"; out="${2:-$(mktemp -d)}"
mkdir -p "$out/home"; log="$out/start.log"; rm -rf "$out/Greenfall.app" "$out/Greenfall.zip" "$out/started"
case "$(uname -s)" in
MINGW*|MSYS*|CYGWIN*)
	game="${GAME:-$out/started}"; limit=180; rm -f "$log"
	if [ -z "${GAME:-}" ]; then
		mkdir "$out/started"
		"$godot" --headless --path "$repo" --export-release "Windows Desktop" "$game/Greenfall.exe" > "$out/export.log" 2>&1 || true
	fi
	[ -f "$game/Greenfall.exe" ] && [ -f "$game/Greenfall.pck" ] || { echo "FAIL: no Greenfall.exe with its Greenfall.pck in $game"; [ ! -f "$out/export.log" ] || grep -a ERROR "$out/export.log" | head -5; exit 1; }
	# On Windows the user folder follows APPDATA, not HOME: the player's saves, settings and logs stay untouched.
	# --quit-after counts real seconds from the start, and the 16 GB laptop loads for 35 to 47 s (docs/PLAYTEST_REPORT.md).
	APPDATA="$(cygpath -w "$out/home")" "$game/Greenfall.exe" --headless --log-file "$log" -- --fresh --orbit --no-intro --quit-after=60 > "$out/out.log" 2>&1 &
	;;
*)
	limit=180
	"$godot" --headless --path "$repo" --export-release "macOS" "$out/Greenfall.zip" > "$out/export.log" 2>&1 || true
	[ -f "$out/Greenfall.zip" ] || { echo "FAIL: no export"; grep -a ERROR "$out/export.log" | head -5; exit 1; }
	ditto -xk "$out/Greenfall.zip" "$out"
	# Started from a plain folder, not as an app: a crash should then not put a system window on the screen.
	mkdir "$out/started"; mv "$out/Greenfall.app/Contents" "$out/started/Game"; rm -rf "$out/Greenfall.app" "$out/started/Game/Info.plist"
	mv "$out/started/Game/Resources/Greenfall.pck" "$out/started/Game/MacOS/"
	HOME="$out/home" "$out/started/Game/MacOS/Greenfall" --headless --log-file "$log" -- --fresh --orbit --no-intro --quit-after="${CHECK_S:-60}" > "$out/out.log" 2>&1 &
	;;
esac
pid=$!; n=0
while kill -0 $pid 2>/dev/null; do
	n=$((n + 1))
	[ $n -lt $limit ] || { kill -9 $pid; echo "FAIL: still running after $limit s"; exit 1; }
	sleep 1
done
code=0; wait $pid || code=$?
if grep -aE "SCRIPT ERROR|Parse Error|Compile Error|Failed to load script" "$out/out.log" "$log" 2>/dev/null | head -20 | grep .; then echo "FAIL: script errors"; exit 1; fi
# A Windows program without a console may print nothing to out.log: its log file has the same lines.
ready="$(cat "$out/out.log" "$log" 2>/dev/null | grep -a "\[loader\] ready" | head -1 || true)"
[ -n "$ready" ] || { echo "FAIL: the game never became ready (exit code $code)"; tail -n 5 "$out/out.log" "$log" 2>/dev/null || true; exit 1; }
[ $code -eq 0 ] || { echo "FAIL: exit code $code"; exit 1; }
echo "OK: the exported game starts, $(echo "$ready" | grep -ao "ready in [0-9]* ms")"
