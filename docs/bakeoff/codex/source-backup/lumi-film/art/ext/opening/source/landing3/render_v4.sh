#!/bin/sh
# The polish pass (the yard buried in trash, trash.py): the plates and the hand-off again, into /tmp/gf3/landing/v4.
# Lumi's layers (voice, bench), the cabin (16) and the look foreground (17) are the round-3 renders, linked in.
#   sh render_v4.sh A     the hand-off's glide, frames 0-57
#   sh render_v4.sh B     plates (after, then before), then the hand-off from its end
#   sh render_v4.sh comp  the shots (GF3_LAND=/tmp/gf3/landing/v4)
cd "$(dirname "$0")/../../../../.." || exit 1
B="python3 art/ext/start/build_start_scene.py --look dusk --res 960x540 --samples 16 --driver art/ext/opening/source/landing3/land.py"
O=/tmp/gf3/landing
S=$O/v4
mkdir -p $S/logs $S/plates
for d in voice_lumi bench_lumi look_fg hatch hatch_p1; do [ -e $S/$d ] || ln -s $O/$d $S/$d; done
case "$1" in
A)  $B --dargs "mode=full state=after shot=handoff hatch=1 frames=0-57 dir=$S/handoff" >> $S/logs/handoff_full.log 2>&1 ;;
B)  $B --dargs "mode=jobs state=after jobs=alone,impact_b,dust,look_bg,wide dir=$S/plates" >> $S/logs/plates_after.log 2>&1
    # 18 and 19 with low litter between their cameras and her path (litter=1; only flat things, under the line to her)
    $B --dargs "mode=jobs state=after jobs=bench,voice litter=1 dir=$S/plates" >> $S/logs/plates_litter.log 2>&1
    $B --dargs "mode=jobs state=before jobs=impact_a dir=$S/plates" >> $S/logs/plates_before.log 2>&1
    # 13: the far town dressed too (33 000 pieces, a 12 min build)
    $B --dargs "mode=jobs state=before jobs=sky dir=$S/plates" >> $S/logs/plates_sky.log 2>&1
    $B --dargs "mode=full state=after shot=handoff hatch=1 frames=$(seq -s, 57 -1 0) dir=$S/handoff" >> $S/logs/handoff_full_b.log 2>&1 ;;
comp)
    for s in alone bench voice handoff impact dust look sky; do GF3_LAND=$S python3 art/ext/opening/source/landing3/comp.py $s --encode; done ;;
*)  echo "usage: sh render_v4.sh A|B|comp" ;;
esac
