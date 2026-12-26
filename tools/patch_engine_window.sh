#!/bin/bash
# Shows the game's window at once on Intel Macs. Godot 4.7.2 makes the window in the boot splash colour and
# orders it to the front, but macOS only draws it when the program next listens to the system. On a very first
# start that is after all the engine's shaders are built, about 45 s later. Here DisplayServerMacOS::show_window
# calls the engine's own force_process_and_drop_events() once, right after the main window is ordered to the
# front. In the source that is one line at its end:
#     if (p_id == MAIN_WINDOW_ID) { force_process_and_drop_events(); }
# The room for it comes from the case of a main window that may not take the keyboard (window/size/no_focus),
# which this game does not use. Other windows take the same steps as before.
#
#   tools/patch_engine_window.sh Greenfall.app      a finished Mac build: Intel half only, then signed again
#   tools/patch_engine_window.sh macos.zip          Godot's Mac export template: the release program, Intel half
#   tools/patch_engine_window.sh program            the program itself
#
# Works on release programs (exported games), not on the editor. Nothing is written unless the place is
# found exactly once. Running it twice is harmless.
set -eu
[ $# -eq 1 ] && [ -e "$1" ] || { echo "usage: $0 Greenfall.app | macos.zip | program"; exit 1; }

patch_file() {
	/usr/bin/env perl - "$1" <<'PERL'
use strict; use warnings;
my $path = shift;
# The second half of show_window at 0x1007caaae, before and after. Same length.
my $old = pack('H*', join('', qw(
	4183be0c010000ff74604c89f64881c60c0100004889dfe8961effff498b5e08488b7808488b35479875044c8b35a8a8
	580441ffd6488b354e987504ba010000004889df4889c141ffd6eb13498b7e08488b35b391750431d2ff157ba8580448
	83c4085b415e415f5dc3837de4004d8b7608743dc745e000000000488d75e04889dfe82b1effff488b7808488b35e097
	7504488b1d41a85804ffd3488b35e8977504ba010000004c89f74889c1ffd3ebae488b35da9775044c89f7eb9a0f1f44
	0000
)));
my $new = pack('H*', join('', qw(
	4183be0c010000ff74664c89f64881c60c0100004889dfe8961effff498b5e08488b7808488b35479875044c8b35a8a8
	580441ffd6488b354e987504ba010000004889df4889c141ffd6eb13498b7e08488b35b391750431d2ff157ba85804eb
	504883c4085b415e415f5dc30f1f40004d8b7608c745e000000000488d75e04889dfe82b1effff488b7808488b35e097
	7504488b1d41a85804ffd3488b35e8977504ba010000004c89f74889c1ffd3ebae837de40075aa4c89ffe873af0000eb
	a090
)));
open(my $f, '+<:raw', $path) or die "cannot open $path\n";
my $data = do { local $/; <$f> };
my $at = index($data, $old);
if ($at < 0 && index($data, $new) >= 0) { print "window already patched: $path\n"; exit 0; }
die "FAIL: this is not the Godot 4.7.2 release program, nothing changed\n" if $at < 0 || index($data, $old, $at + 1) >= 0;
seek($f, $at, 0) or die "seek failed\n"; print $f $new or die "write failed\n"; close $f or die "write failed\n";
print "window patched: $path\n";
PERL
}

case "$1" in
*.app|*.app/)
	app="${1%/}"
	for program in "$app"/Contents/MacOS/*; do patch_file "$program"; done
	codesign --force --sign - --preserve-metadata=identifier,entitlements,flags "$app"
	codesign --verify --strict "$app" && echo "signed: $app"
	;;
*.zip)
	zip="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"; tmp="$(mktemp -d)"
	trap 'rm -rf "$tmp"' EXIT
	unzip -q "$zip" -d "$tmp"
	patch_file "$tmp/macos_template.app/Contents/MacOS/godot_macos_release.universal"
	(cd "$tmp" && zip -qry new.zip macos_template.app)
	mv "$tmp/new.zip" "$zip"; echo "written: $zip"
	;;
*) patch_file "$1" ;;
esac
