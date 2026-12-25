#!/bin/bash
# Lets the Mac builds of a project folder use a patched copy of Godot's export template
# (tools/patch_engine_lights.sh: lamp code that is safe on the 2019 Intel MacBooks' graphics,
# tools/patch_engine_window.sh: the window shows at once on a first start).
# The installed template stays as it is. It writes the copy's place into that folder's
# export_presets.cfg, so run it on a copy of the project, as tools/make_builds.sh does.
# Stops when the program in the template is not Godot 4.7.2's, before or after the patch.
# usage: tools/patched_template.sh PROJECT_COPY OUT_FOLDER [macos.zip]
#        tools/patched_template.sh check Greenfall.zip      is the patched engine in this finished build?
set -eu
original=6135ad137facbb26cd73a5f7f7d541d334a84fc81650e870ef075cdd14a129cd
patched=dbc16a8dbb188340b1a03d28e956643987c66996a7da037726014f887678710f
here="$(cd "$(dirname "$0")" && pwd)"

if [ "$1" = check ]; then
	tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
	unzip -p "$2" '*.app/Contents/MacOS/*' > "$tmp/program"
	# Signing changes the program's checksum, so ask the patch itself.
	bash "$here/patch_engine_lights.sh" "$tmp/program" | grep -q "^already patched" || { echo "FAIL: $2 does not have the patched engine"; exit 1; }
	bash "$here/patch_engine_window.sh" "$tmp/program" | grep -q "^window already patched" || { echo "FAIL: $2 does not show its window at once"; exit 1; }
	echo "OK: $2 has the patched engine"; exit 0
fi

presets="$1/export_presets.cfg"; out="$(cd "$2" && pwd)/macos_patched.zip"; from="${3:-}"
for dir in "$HOME/Library/Application Support/Godot" "$HOME/.local/share/godot"; do
	[ -n "$from" ] || [ ! -f "$dir/export_templates/4.7.2.stable/macos.zip" ] || from="$dir/export_templates/4.7.2.stable/macos.zip"
done
[ -f "$from" ] || { echo "FAIL: no Godot 4.7.2 export template macos.zip"; exit 1; }
expect() { # the checksum of the release program in the copy
	sum="$(unzip -p "$out" macos_template.app/Contents/MacOS/godot_macos_release.universal | shasum -a 256 | cut -d' ' -f1)"
	[ "$sum" = "$1" ] || { rm -f "$out"; echo "FAIL: wrong checksum, $2: $sum"; exit 1; }
}
cp "$from" "$out"
expect $original "$from is not the untouched Godot 4.7.2 template"
bash "$here/patch_engine_lights.sh" "$out"
bash "$here/patch_engine_window.sh" "$out"
expect $patched "the patched program is not the tested one"
OUT="$out" perl -ne '
	$mac = 0 if /^\[preset\.\d+\]/; $mac = 1 if /^platform="macOS"/;
	next if $mac && /^custom_template\/release=/;
	print; if ($mac && /^\[preset\.\d+\.options\]/) { print "\ncustom_template/release=\"$ENV{OUT}\"\n"; $n++ }
	END { die "FAIL: no Mac preset\n" unless $n }' "$presets" > "$presets.new"
mv "$presets.new" "$presets"
echo "OK: the Mac builds of $1 use $out"
