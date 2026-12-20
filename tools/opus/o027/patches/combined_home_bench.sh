#!/bin/bash
# home-hub rows (where O044 can act) on base / D1+D2 / combined
export XDG_DATA_HOME=/tmp/xdg/O027/d XDG_CACHE_HOME=/tmp/xdg/O027/c XDG_CONFIG_HOME=/tmp/xdg/O027/cf
for tree in base:/tmp/o027c/base p2:/tmp/o027_patch2 comb:/tmp/o027c/comb; do
 tag=${tree%%:*}; dir=${tree#*:}; OUT=/tmp/o027c/home/$tag; mkdir -p $OUT; cd $dir
 run() { local name=$1 planet=$2 hub=$3; shift 3
	timeout 2400 nice -n 10 godot --headless --path . -s res://tools/opus/o027/haul_stress.gd -- --fresh --orbit --no-intro \
		--orbit-planet=$planet --save-dir=o027h$tag$name --o027-hub=$hub --o027-sha=$tag --o027-seconds=3600 --o027-step=0.25 --o027-seeds=2 "$@" 2>&1 \
		| grep "^\[o027\]\|SCRIPT ERROR" > "$OUT/$name.log"; }
 run h_o0 ochre 0 --o027-only=1:1,3:1 --o027-clean-type=sand_sifter
 run h_r0 rime 0 --o027-only=1:1,3:1 --o027-clean-type=frost_plow
 run h_v0 verdance 0 --o027-only=1:1,3:1
done
