#!/bin/sh
# Round 3, the landing (shots 13-21): every render, in order. Each step skips frames that exist, so it can be run again
# after a stop. Two processes at most at one time (the CPU is shared): run the steps of QUEUE A in one shell and QUEUE B
# in another, or one after the other.   sh render_all.sh A | B | comp
cd "$(dirname "$0")/../../../../.." || exit 1
B="python3 art/ext/start/build_start_scene.py --look dusk --res 960x540 --samples 16 --driver art/ext/opening/source/landing3/land.py"
S=/tmp/gf3/landing
mkdir -p $S/logs
case "$1" in
A)  # the hand-off's glide: whole frames (about 2.5 min each on a shared core)
    $B --dargs "mode=full state=after shot=handoff hatch=1 frames=0-57 dir=$S/handoff" >> $S/logs/handoff_full.log 2>&1
    ;;
B)  # plates, then the layers
    $B --dargs "mode=jobs state=before jobs=impact_a,sky" >> $S/logs/plates_before.log 2>&1
    $B --dargs "mode=jobs state=after jobs=impact_b,dust,voice,look_bg,alone,bench" >> $S/logs/plates_after.log 2>&1
    $B --dargs "mode=lumi state=after job=voice frames=0-150" >> $S/logs/voice_lumi.log 2>&1
    # 17: the cabin, the hatch and the crash dirt from the cradle, at 60 % size (frames 1-13 are frame 0: the hatch is shut)
    $B --dargs "mode=fg state=after shot=look frames=0,14-76 scale=60" >> $S/logs/look_fg.log 2>&1
    for i in 01 02 03 04 05 06 07 08 09 10 11 12 13; do cp $S/look_fg/g_0000.png $S/look_fg/g_00$i.png; done
    # 16: whole frames (frames 1-35 are frame 0), and frame 0 once more with the low-battery lamp on (the pulse is mixed in comp.py)
    $B --dargs "mode=fg state=after shot=hatch frames=0,36-133 over=1.08 lampstrip=0.35 dir=$S/hatch" >> $S/logs/hatch.log 2>&1
    $B --dargs "mode=fg state=after shot=hatch frames=0 pulse=1 over=1.08 lampstrip=0.35 dir=$S/hatch_p1" >> $S/logs/hatch_p1.log 2>&1
    $B --dargs "mode=lumi state=after job=bench frames=0-191" >> $S/logs/bench_lumi.log 2>&1
    ;;
comp)
    for s in sky impact dust hatch look voice bench alone handoff; do python3 art/ext/opening/source/landing3/comp.py $s --encode; done
    ;;
*)  echo "usage: sh render_all.sh A|B|comp" ;;
esac
