#!/bin/bash
# O027 sweep: one godot at a time, logs to $OUT (default /tmp/o027). Run from the worktree root.
OUT=${OUT:-/tmp/o027}; mkdir -p "$OUT"
export XDG_DATA_HOME=/tmp/xdg/O027/d XDG_CACHE_HOME=/tmp/xdg/O027/c XDG_CONFIG_HOME=/tmp/xdg/O027/cf
SHA=$(git rev-parse --short HEAD 2>/dev/null || echo patched)
run() {  # name planet hub extra...
	local name=$1 planet=$2 hub=$3; shift 3
	timeout 2400 nice -n 10 godot --headless --path . -s res://tools/opus/o027/haul_stress.gd -- --fresh --orbit --no-intro \
		--orbit-planet=$planet --save-dir=o027$name --o027-hub=$hub --o027-sha=$SHA --o027-seconds=3600 --o027-step=0.25 --o027-seeds=2 "$@" 2>&1 \
		| grep "^\[o027\]\|SCRIPT ERROR\|ERROR:" > "$OUT/$name.log"
}
case "$1" in
	late)
		run r_h3 rime 3 --o027-only=1:1,3:1,6:1,6:2,12:2,12:4 --o027-clean-type=frost_plow
		run a_h11 anvil 11 --o027-only=1:1,2:1,3:1,6:2,12:4 --o027-clean-type=scrap_cutter
		run o_h5 ochre 5 --o027-only=1:1,2:1,3:1,6:2,12:4 --o027-clean-type=sand_sifter ;;
	home)
		run v_h0 verdance 0 --o027-only=1:1,3:1,6:1,6:2,12:2,12:4
		run v_h0b verdance 0 --o027-bridge=1 --o027-only=1:1,3:1,6:1,6:2,12:2,12:4 ;;
	tiers)
		run v_h1_t2 verdance 1 --o027-haul-tier=2 --o027-only=3:1,6:1,12:1,12:2,12:4
		run v_h1_t3 verdance 1 --o027-haul-tier=3 --o027-only=3:1,6:1,12:1,12:2,12:4 ;;
	v1)
		run v_h1 verdance 1 ;;
	d2)  # same configs on base and on a patched copy (OUT differs)
		run d2_o5 ochre 5 --o027-only=1:1,3:1,6:2 --o027-clean-type=sand_sifter
		run d2_v1 verdance 1 --o027-only=1:1,3:1,6:2
		run d2_r3 rime 3 --o027-only=1:1,3:1 --o027-clean-type=frost_plow
		run d2_a11 anvil 11 --o027-only=1:1,3:1 --o027-clean-type=scrap_cutter
		run d2_v0b verdance 0 --o027-bridge=1 --o027-only=1:1,3:1,6:2 ;;
	age)
		for a in 0 10 30; do run age${a}_v1 verdance 1 --o027-age=$a:60 --o027-only=2:1,3:1,6:1,12:3; done ;;
	d1)  # a painted strip from a far yard to 140 m past its region (zone limit + 80 m)
		run d1_v1 verdance 1 --o027-strip=426 --o027-only=1:1,2:1 --o027-keep=1.0
		run d1s_v1 verdance 1 --o027-strip=426 --o027-only=1:1 --o027-keep=0.0 --o027-seeds=1 ;;
esac
