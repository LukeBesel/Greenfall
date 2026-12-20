#!/bin/bash
OUT=${OUT:-/tmp/o027c/bench}; mkdir -p $OUT
export XDG_DATA_HOME=/tmp/xdg/O027/d XDG_CACHE_HOME=/tmp/xdg/O027/c XDG_CONFIG_HOME=/tmp/xdg/O027/cf
cd /tmp/o027c/comb
run() { local name=$1 planet=$2 hub=$3; shift 3
	timeout 2400 nice -n 10 godot --headless --path . -s res://tools/opus/o027/haul_stress.gd -- --fresh --orbit --no-intro \
		--orbit-planet=$planet --save-dir=o027c$name --o027-hub=$hub --o027-sha=comb --o027-seconds=3600 --o027-step=0.25 --o027-seeds=2 "$@" 2>&1 \
		| grep "^\[o027\]\|SCRIPT ERROR\|ERROR:" > "$OUT/$name.log"; }
run d2_o5 ochre 5 --o027-only=1:1,3:1 --o027-clean-type=sand_sifter
run d2_v0b verdance 0 --o027-bridge=1 --o027-only=1:1,3:1,6:2
run d2_r3 rime 3 --o027-only=1:1 --o027-clean-type=frost_plow
run d1s_v1 verdance 1 --o027-strip=426 --o027-only=1:1 --o027-keep=0.0 --o027-seeds=1
