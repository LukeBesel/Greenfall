#!/bin/bash
# Release step for the Mac build: puts the shaders a first launch compiled into the project, so the
# next export ships them (systems/shader_preheat.gd unpacks them on a player's first launch).
# 1. export; 2. start that app once with an empty save folder and wait for the game;
# 3. tools/pack_shader_cache.sh "<save folder>/shader_cache"; 4. export again.
# Run it again after a new engine version or new materials: files that no longer fit are ignored.
set -e
from="$1/SceneForwardClusteredShaderRD"; to="$(cd "$(dirname "$0")/.." && pwd)/shader_cache"
[ -d "$from" ] || { echo "no scene shaders in $1"; exit 1; }
rm -rf "$to"; mkdir -p "$to"; cp -R "$from" "$to/"
find "$to" -type d -empty -delete
echo "$(find "$to" -type f | wc -l | tr -d ' ') files, $(du -sh "$to" | cut -f1)"
