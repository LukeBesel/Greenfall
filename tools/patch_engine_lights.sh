#!/bin/bash
# Makes Godot 4.7.2's Forward+ lamp code safe on AMD RDNA1 graphics (Radeon Pro 5300M to 5700 XT,
# RX 5500 to 5700). The engine finds its lamps with "subgroup" steps; on those chips a step can
# return a wrong loop end of 134 million, and the graphics chip hangs (Godot issue 122671).
# Godot compiles that shader text on the player's computer, so the text inside the program is
# replaced here with a version without those steps. Same length, same picture.
#
#   tools/patch_engine_lights.sh Greenfall.app      a finished Mac build: Intel half only, then signed again
#   tools/patch_engine_lights.sh macos.zip          Godot's Mac export template: Intel half only
#   tools/patch_engine_lights.sh Greenfall.exe      a Windows or Linux build or template
#
# Works on a copy or not at all: nothing is written unless every place is found. Running it twice is harmless.
set -eu
[ $# -eq 1 ] && [ -e "$1" ] || { echo "usage: $0 Greenfall.app | macos.zip | program"; exit 1; }

patch_file() {
	/usr/bin/env perl - "$1" <<'PERL'
use strict; use warnings;
my $path = shift;
open(my $f, '<:raw', $path) or die "cannot read $path\n";
my $data = do { local $/; <$f> }; close $f;

# The part to change: all of it, or the Intel half of a Mac program for both kinds of chip.
my ($start, $size) = (0, length $data);
if (substr($data, 0, 4) eq "\xCA\xFE\xBA\xBE") {
	my $found = 0;
	for my $i (0 .. unpack('N', substr($data, 4, 4)) - 1) {
		my ($cpu, $sub, $off, $len) = unpack('N4', substr($data, 8 + 20 * $i, 16));
		($start, $size, $found) = ($off, $len, 1) if $cpu == 0x01000007;
	}
	die "FAIL: no Intel half in $path\n" unless $found;
}
my $part = substr($data, $start, $size);

sub fit { # the new text, filled up with spaces to the old length
	my ($old, $new) = @_;
	die "FAIL: new text too long\n" if length $new > length $old;
	return $new . ' ' x (length($old) - length($new));
}
my $S = '\s*';
my @jobs = (
	['lamp loop ends', 5, qr/item_from = subgroupBroadcastFirst\(subgroupMin\(item_from\)\);${S}item_to = subgroupBroadcastFirst\(subgroupMax\(item_to\)\);/,
		'item_to = min(item_to, implementation_data.max_cluster_element_count_div_32);'],
	['lamp masks', 5, qr/uint merged_mask = subgroupBroadcastFirst\(subgroupOr\(mask\)\);/, 'uint merged_mask = mask;'],
	['lamp map loop', 1, qr/while \(true\) \{${S}uint first = subgroupBroadcastFirst\(cluster_offset\);${S}mask = subgroupBallot\(first == cluster_offset\);${S}if \(first == cluster_offset\) \{${S}break;${S}\}${S}\}${S}cluster_thread_group_index = subgroupBallotExclusiveBitCount\(mask\);/,
		'cluster_thread_group_index = 0;'],
	['lamp map depths', 1, qr/z_write_bit = subgroupOr\(z_write_bit\);/, ''],
);
my ($done, $all) = (0, 0);
for my $job (@jobs) {
	my ($name, $want, $old, $new) = @$job;
	my $n = ($part =~ s/($old)/fit($1, $new)/ge) || 0;
	print "  $name: $n of $want\n";
	$done += $n; $all += $want;
}
my $was = () = $part =~ /item_to = min\(item_to, implementation_data\.max_cluster_element_count_div_32\);/g;
if ($done == 0 && $was == 5) { print "already patched: $path\n"; exit 0; }
die "FAIL: this is not the Godot 4.7.2 shader text, nothing changed\n" if $done != $all;
die "FAIL: length changed\n" if length $part != $size;
substr($data, $start, $size) = $part;
open(my $o, '+<:raw', $path) or die "cannot write $path\n";
print $o $data or die "write failed\n"; close $o or die "write failed\n";
print "patched: $path\n";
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
	for program in "$tmp"/macos_template.app/Contents/MacOS/*; do patch_file "$program"; done
	(cd "$tmp" && zip -qry new.zip macos_template.app)
	mv "$tmp/new.zip" "$zip"; echo "written: $zip"
	;;
*) patch_file "$1" ;;
esac
