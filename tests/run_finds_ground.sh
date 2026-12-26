#!/usr/bin/env bash
# From an imported checkout: bash tests/run_finds_ground.sh [planet ...]
# Use a fresh process per planet so the biggest globes never share memory.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
if [ "$#" -eq 0 ]; then
    set -- verdance ochre tidewell rime anvil
fi
status=0
for planet in "$@"; do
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
