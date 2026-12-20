#!/bin/bash
# C201 runner. Usage: tools/claude2/c201/run.sh <variant> [gut args...]
#   variant: base | o011 | o029 | o011_o029 | c201 | o011_o029_c201 (a patch in tools/claude2/c201/patches)
# Applies the variant's diff to the tracked files of THIS worktree, runs the test
# under the snapshot shim, then always restores the tracked files.
# Env: C201_TEST (default res://tests/test_c2_201.gd), C201_NOSHIM=1 to run without the shim.
set -u
cd "$(dirname "$0")/../../.."
V=${1:-base}; shift || true
W=/tmp/c201/$V; mkdir -p "$W/snap" /tmp/xdg/C201/$V
export XDG_DATA_HOME=/tmp/xdg/C201/$V/data XDG_CONFIG_HOME=/tmp/xdg/C201/$V/config XDG_CACHE_HOME=/tmp/xdg/C201/$V/cache
[ -f /tmp/c201/snapfs.so ] || gcc -shared -fPIC -O2 -o /tmp/c201/snapfs.so tools/claude2/c201/snapfs.c -ldl
restore() { git checkout -q -- systems autoload 2>/dev/null; rm -f systems/*.orig systems/*.rej; }
trap restore EXIT
if [ "$V" != base ]; then
  patch -p1 -s --no-backup-if-mismatch < tools/claude2/c201/patches/$V.diff || { echo "patch $V failed"; exit 2; }
fi
export C201_WATCH=c2_201 C201_SNAP=$W/snap
[ "${C201_NOSHIM:-}" = 1 ] || export LD_PRELOAD=/tmp/c201/snapfs.so
timeout ${C201_TIMEOUT:-900} godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=${C201_TEST:-res://tests/test_c2_201.gd} "$@" -gexit 2>&1
