#!/usr/bin/env bash
# Re-records data/orbit_preload.json: one list per quality preset (q0 Low .. q3 Ultra), each what a
# fresh globe build loads or meshes on the main thread at that preset (planet/orbit_preload.gd).
# Run after changing what the globe build loads. Headless; about a minute per preset.
set -e
cd "$(dirname "$0")/.."
for q in 0 1 2 3; do
	godot --headless --path . -- --fresh --orbit --no-intro --quality=$q --record-preload --quit-after=30 2>&1 | grep "preload list" || { echo "record q$q failed"; exit 1; }
done
