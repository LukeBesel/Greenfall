#!/usr/bin/env bash
# C306 native matrix: run tests/test_c2_306.gd with the whole user data folder (XDG_DATA_HOME)
# under folder names with spaces and non-ASCII, then copy a played tree between XDG roots with cp -a
# and load it there (tests/test_c2_306.gd test_user_dir_resolves_and_round_trips + the phase test
# in tests/test_c2_306_xdg.gd). Usage: tools/claude2/c306/matrix.sh [label...]
set -u
cd "$(dirname "$0")/../../.."
BASE=/tmp/xdg/C306/matrix
declare -A ROOTS=(
  [plain]="$BASE/plain"
  [space]="$BASE/with space/data dir"
  [nfc]="$BASE/Grüne Wiese/Dätä"
  [nfd]="$BASE/$(printf 'Gru\xcc\x88ne Wiese/Da\xcc\x88ta\xcc\x88')"
  [cjk]="$BASE/日本語 ユーザー/データ"
  [emoji]="$BASE/🌱 Sprout/👨‍👩‍👧 data"
  [punct]="$BASE/a'b\$HOME%PATH%;#&()[]{}~!@^+=,/d"
)
labels=("$@"); [ ${#labels[@]} -eq 0 ] && labels=(plain space nfc nfd cjk emoji punct)
gut() {  # $1 data root, $2 test file, rest env
  local root="$1" t="$2"; shift 2
  mkdir -p "$root"
  env XDG_DATA_HOME="$root" XDG_CONFIG_HOME=/tmp/xdg/C306/config XDG_CACHE_HOME=/tmp/xdg/C306/cache "$@" \
    timeout 600 godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest="res://tests/$t" -gexit 2>&1 \
    | grep -E "SCRIPT ERROR|^\s+at:|\[c306|Passing Tests|Failing Tests|Asserts|^res://|\[Failed\]|\[Pending\]" | sed 's/^/    /'
  return "${PIPESTATUS[0]}"
}
fail=0
for l in "${labels[@]}"; do
  r="${ROOTS[$l]}"
  echo "== $l: $r"
  rm -rf "$r"
  t0=$(date +%s.%N)
  gut "$r" test_c2_306.gd C306_EXPECT="$r" || fail=1
  echo "   took $(python3 -c "print(round($(date +%s.%N)-$t0,1))") s"
done
# Cross-root copy: write in plain, cp -a into each other root, verify + play on, cp -a back, verify.
P="$BASE/xplain"; rm -rf "$P"
echo "== cross-copy: write in $P"
gut "$P" test_c2_306_xdg.gd C306_PHASE=write || fail=1
for l in "${labels[@]}"; do
  [ "$l" = plain ] && continue
  r="${ROOTS[$l]}-x"; rm -rf "$r"; mkdir -p "$r"
  cp -a "$P/." "$r/"
  echo "== cross-copy into $l: $r"
  gut "$r" test_c2_306_xdg.gd C306_PHASE=verify_and_play C306_TAG="$l" || fail=1
  B="$BASE/xback-$l"; rm -rf "$B"; mkdir -p "$B"; cp -a "$r/." "$B/"
  gut "$B" test_c2_306_xdg.gd C306_PHASE=verify_back C306_TAG="$l" || fail=1
  rm -rf "$r" "$B"
done
echo "MATRIX $([ $fail = 0 ] && echo PASS || echo FAIL)"
exit $fail
