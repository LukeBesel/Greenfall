#!/bin/bash
# Release check: exports the Mac app, starts it without a window and fails on any script error.
# The exported game reads scripts more strictly than the editor the tests run in, so run this
# before handing out any build. usage: tools/check_export.sh GODOT [OUT_FOLDER]
set -eu
godot="$1"; repo="$(cd "$(dirname "$0")/.." && pwd)"; out="${2:-$(mktemp -d)}"
mkdir -p "$out/home"; log="$out/start.log"; rm -rf "$out/Greenfall.app" "$out/Greenfall.zip" "$out/started"
"$godot" --headless --path "$repo" --export-release "macOS" "$out/Greenfall.zip" > "$out/export.log" 2>&1 || true
[ -f "$out/Greenfall.zip" ] || { echo "FAIL: no export"; grep -a ERROR "$out/export.log" | head -5; exit 1; }
ditto -xk "$out/Greenfall.zip" "$out"
# Started from a plain folder, not as an app: a crash should then not put a system window on the screen.
mkdir "$out/started"; mv "$out/Greenfall.app/Contents" "$out/started/Game"; rm -rf "$out/Greenfall.app" "$out/started/Game/Info.plist"
mv "$out/started/Game/Resources/Greenfall.pck" "$out/started/Game/MacOS/"
HOME="$out/home" "$out/started/Game/MacOS/Greenfall" --headless --log-file "$log" -- --fresh --orbit --no-intro --quit-after="${CHECK_S:-60}" > "$out/out.log" 2>&1 &
pid=$!; n=0
while kill -0 $pid 2>/dev/null; do
	n=$((n + 1))
	[ $n -lt 180 ] || { kill -9 $pid; echo "FAIL: still running after 180 s"; exit 1; }
	sleep 1
done
code=0; wait $pid || code=$?
if grep -aE "SCRIPT ERROR|Parse Error|Compile Error|Failed to load script" "$out/out.log" "$log" 2>/dev/null | head -20 | grep .; then echo "FAIL: script errors"; exit 1; fi
grep -aq "\[loader\] ready" "$out/out.log" || { echo "FAIL: the game never became ready (exit code $code)"; tail -5 "$out/out.log"; exit 1; }
[ $code -eq 0 ] || { echo "FAIL: exit code $code"; exit 1; }
echo "OK: the exported game starts, $(grep -ao "ready in [0-9]* ms" "$out/out.log" | head -1)"
