#!/usr/bin/env bash
# X030: run the equiv phase at several frame rates, one Godot at a time.
# usage: series.sh CHECKOUT LABEL "30 60 120 144" GAME_S SEED [JITTER]
co=$1; label=$2; rates=$3; gs=$4; sd=$5; jit=${6:-0}; shift 6 2>/dev/null; more="$*"
out=/home/claude/x030/tools/opus/x030/logs; mkdir -p $out
for f in $rates; do
  bash $co/tools/opus/x030/run.sh 500 $out ${label}_s${sd}_f${f}_j${jit} equiv --o251-game-s=$gs --x005-seed=$sd --x005-fps=$f --x030-jitter=$jit $more
  grep "equiv END" $out/${label}_s${sd}_f${f}_j${jit}_500_equiv.log | tail -1
done
