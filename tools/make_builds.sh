#!/bin/bash
# Test builds from a clean copy of the last commit (work that is not committed stays out), named with
# the commit, with checksums. docs/BUILDS.md (copied beside the builds) is for testers.
# On a Mac: the Mac app (both chip kinds) and the Windows game. A file over 480 MB is cut into parts:
# `cat NAME.part* > NAME` joins them, on Windows `copy /b NAME.partaa+NAME.partab NAME`.
# Each build is started once without a window and a script error stops the run. There is no Windows
# there, so its pack is started with this Godot: the Windows program itself is never run.
# On Windows (Git Bash): the Windows game only, as one whole zip. The zip is unpacked into
# OUT_FOLDER/unpacked and the real Greenfall.exe is started from there; that folder stays, to play.
# Needs Godot's export templates. On a Mac without the Windows ones only its pack is made (-pack-only).
# usage: tools/make_builds.sh GODOT OUT_FOLDER    (a folder without git: ID=name, built as it is)
set -eu
godot="$1"; repo="$(cd "$(dirname "$0")/.." && pwd)"; mkdir -p "$2"; out="$(cd "$2" && pwd)"
case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) on_windows=1;; *) on_windows=0;; esac
id="${ID:-$(git -C "$repo" rev-parse --short=8 HEAD)}"; src="$out/src"; win="Greenfall-windows-$id"
[ "$(df -Pk "$out" | awk 'NR==2 {print int($4 / 1048576)}')" -ge 10 ] || { echo "FAIL: under 10 GB free in $out"; exit 1; }
rm -rf "$src" "$out/mac" "$out/home" "$out/start" "$out/unpacked" "$out"/Greenfall-* "$out/SHA256SUMS.txt"; mkdir -p "$src" "$out/home/empty"
if [ -z "${ID:-}" ]; then git -C "$repo" archive HEAD | tar -x -C "$src"; else cp -R "$repo/." "$src"; fi
# Importing from nothing takes minutes: start from this folder's imported files, Godot redoes what changed.
[ -d "$src/.godot" ] || [ ! -d "$repo/.godot" ] || cp -R "$repo/.godot" "$src/.godot"
# The import can crash part of the way (seen on a Mac and on Windows); what is done stays done, so go on.
for try in 1 2 3; do "$godot" --headless --path "$src" --import > "$out/import.log" 2>&1 && break; [ $try -lt 3 ] || { echo "FAIL: the import crashed three times"; exit 1; }; done

if [ $on_windows = 1 ]; then
	step() { echo "[$((SECONDS / 60)) min $((SECONDS % 60)) s] $*"; }
	# Paths go through the environment: a space or an apostrophe in a folder name then does no harm.
	pshell() { FROM="$(cygpath -w "$1")" TO="$(cygpath -w "$2")" powershell.exe -NoProfile -NonInteractive -Command "\$ErrorActionPreference = 'Stop'; \$ProgressPreference = 'SilentlyContinue'; $3" < /dev/null; }
	step "imported (try $try), exporting"
	mkdir "$out/$win"; code=0
	"$godot" --headless --path "$src" --export-release "Windows Desktop" "$out/$win/Greenfall.exe" > "$out/windows.log" 2>&1 || code=$?
	[ $code -eq 0 ] && [ -s "$out/$win/Greenfall.exe" ] && [ -s "$out/$win/Greenfall.pck" ] || { echo "FAIL: no Windows export (exit code $code)"; grep -a ERROR "$out/windows.log" | tail -5; exit 1; }
	step "exported, making the zip"
	pshell "$out/$win" "$out/$win.zip" 'Compress-Archive -LiteralPath $env:FROM -DestinationPath $env:TO'
	step "zipped, unpacking it into $out/unpacked"
	pshell "$out/$win.zip" "$out/unpacked" 'Expand-Archive -LiteralPath $env:FROM -DestinationPath $env:TO'
	for f in Greenfall.exe Greenfall.pck; do cmp "$out/$win/$f" "$out/unpacked/$win/$f" || { echo "FAIL: $f came out of the zip different"; exit 1; }; done
	step "unpacked and the same, starting the game from there"
	GAME="$out/unpacked/$win" bash "$src/tools/check_export.sh" "$godot" "$out/start"
	cd "$out"; cp "$src/docs/BUILDS.md" .; sha256sum "$win.zip" > SHA256SUMS.txt
	rm -rf "$src" "$out/home" "${out:?}/$win"; step "done"; ls -l "$out"; exit 0
fi

bash "$src/tools/patched_template.sh" "$src" "$out"
bash "$src/tools/check_export.sh" "$godot" "$out/mac"
bash "$src/tools/patched_template.sh" check "$out/mac/Greenfall.zip"
mv "$out/mac/Greenfall.zip" "$out/Greenfall-mac-$id.zip"

mkdir "$out/$win"
"$godot" --headless --path "$src" --export-release "Windows Desktop" "$out/$win/Greenfall.exe" > "$out/windows.log" 2>&1 || true
if [ ! -f "$out/$win/Greenfall.exe" ]; then
	echo "Windows: no program, only the pack. Missing: $(grep -a "export_templates.*release" "$out/windows.log" | sed 's/.*export_templates/export_templates/' | tr '\n' ' ')"
	mv "$out/$win" "$out/$win-pack-only"; win="$win-pack-only"
	"$godot" --headless --path "$src" --export-pack "Windows Desktop" "$out/$win/Greenfall.pck" >> "$out/windows.log" 2>&1 || true
fi
log="$out/windows_start.log"; code=0
(cd "$out/home/empty" && HOME="$out/home" "$godot" --headless --path . --main-pack "$out/$win/Greenfall.pck" -- --fresh --orbit --no-intro --quit-after="${CHECK_S:-60}" > "$log" 2>&1) || code=$?
if grep -aE "SCRIPT ERROR|Parse Error|Compile Error|Failed to load script" "$log" | head -20 | grep .; then echo "FAIL: script errors in the Windows pack"; exit 1; fi
grep -aq "\[loader\] ready" "$log" && [ $code -eq 0 ] || { echo "FAIL: the Windows pack never became ready (exit code $code)"; tail -5 "$log"; exit 1; }
echo "OK: the Windows pack starts, $(grep -ao "ready in [0-9]* ms" "$log" | head -1)"

cd "$out"; cp "$src/docs/BUILDS.md" .; zip -qr "$win.zip" "$win"
for f in Greenfall-*.zip; do
	shasum -a 256 "$f" >> SHA256SUMS.txt
	[ "$(wc -c < "$f")" -gt 480000000 ] || continue
	split -b 480000000 "$f" "$f.part"; shasum -a 256 "$f".part* >> SHA256SUMS.txt; rm "$f"
done
rm -rf "$src" "$out/mac" "$out/home" "$out/$win" "$out/macos_patched.zip"; ls -l "$out"
