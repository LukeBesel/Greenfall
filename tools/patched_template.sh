#!/bin/bash
# Lets the Mac builds of a project folder use a patched copy of Godot's export template
# (tools/patch_engine_lights.sh: lamp code that is safe on the 2019 Intel MacBooks' graphics).
# The installed template stays as it is. It writes the copy's place into that folder's
# export_presets.cfg, so run it on a copy of the project, as tools/make_builds.sh does.
# usage: tools/patched_template.sh PROJECT_COPY OUT_FOLDER [macos.zip]
set -eu
here="$(cd "$(dirname "$0")" && pwd)"; presets="$1/export_presets.cfg"; out="$(cd "$2" && pwd)/macos_patched.zip"
from="${3:-}"
for dir in "$HOME/Library/Application Support/Godot" "$HOME/.local/share/godot"; do
	[ -n "$from" ] || [ ! -f "$dir/export_templates/4.7.2.stable/macos.zip" ] || from="$dir/export_templates/4.7.2.stable/macos.zip"
done
[ -f "$from" ] || { echo "FAIL: no Godot 4.7.2 export template macos.zip"; exit 1; }
cp "$from" "$out"
bash "$here/patch_engine_lights.sh" "$out"
OUT="$out" perl -ne '
	$mac = 0 if /^\[preset\.\d+\]/; $mac = 1 if /^platform="macOS"/;
	next if $mac && /^custom_template\/release=/;
	print; if ($mac && /^\[preset\.\d+\.options\]/) { print "\ncustom_template/release=\"$ENV{OUT}\"\n"; $n++ }
	END { die "FAIL: no Mac preset\n" unless $n }' "$presets" > "$presets.new"
mv "$presets.new" "$presets"
echo "OK: the Mac builds of $1 use $out"
