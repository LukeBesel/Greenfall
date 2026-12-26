#!/usr/bin/env bash
# From an imported checkout: bash tests/run_finds_ground.sh [planet ...]
# Use a fresh process per planet so the biggest globes never share memory.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
# Godot 4.7 uses XDG_DATA_HOME on Linux and HOME/Library on macOS.
# On a native Windows build these variables cannot redirect user://.
case "$(uname -s)" in
    Linux|Darwin) ;;
    *) echo "This walk requires an isolated Linux or macOS user directory." >&2; exit 2 ;;
esac
if [ "$#" -eq 0 ]; then
    set -- verdance ochre tidewell rime anvil
fi
# Autoloads can consult user:// before the scene disables saves. Keep even
# settings and imported user data outside the developer's home directory.
tmp_root=$(cd -- "${TMPDIR:-/tmp}" && pwd -P) || exit 1
run_dir=$(mktemp -d "$tmp_root/greenfall-finds.XXXXXXXX") || exit 1
trap 'rm -rf -- "$run_dir"' EXIT
status=0
for planet in "$@"; do
    case "$planet" in
        verdance|ochre|tidewell|rime|anvil) ;;
        *) echo "Unknown planet: $planet" >&2; exit 2 ;;
    esac
    home=$(mktemp -d "$run_dir/planet.XXXXXXXX") || exit 1
    export HOME="$home" XDG_DATA_HOME="$home/data" XDG_CONFIG_HOME="$home/config" XDG_CACHE_HOME="$home/cache"
    mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" || exit 1
    "${GODOT:-godot}" --headless --path . --quit-after 500000 res://tests/support/finds_ground_walk.tscn -- \
        --fresh --nosave --no-steam --orbit --no-intro --hop-skip \
        --planet-start="$planet" --orbit-planet="$planet" 2>&1 | \
    awk -v planet="$planet" '
        { print }
        /SCRIPT ERROR:/ { failed = 1 }
        $1 == "[finds-ground]" && $2 == planet ":" && $3 + 0 > 0 && $(NF - 1) == "0" { complete = 1 }
        END { exit (failed || !complete) }
    ' || status=1
done
exit "$status"
