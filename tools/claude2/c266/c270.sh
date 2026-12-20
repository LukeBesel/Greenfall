#!/bin/bash
# C270: one cut launch and its reloads. Usage: tools/claude2/c266/c270.sh <cut: ascent|arrival|none> <tag>
# Process 1: fresh Rime, 45 % fixture, real launch cut by a window close + quit.
# Processes 2 and 3: plain boots of the same save dir (Continue), --c270-phase=resume.
CUT=$1; TAG=$2
D="$(dirname "$0")"
export C266_SAVE=c270_$TAG C266_TIMEOUT=1200
C266_START="--fresh --orbit --no-intro --planet-start=rime --orbit-arrive" "$D/run.sh" depart /tmp/c270_${TAG}_1.log --c270-cut=$CUT > /dev/null 2>&1
echo "p1 rc=$?"
if [ "$CUT" != "none" ]; then
  for i in 2 3; do
    C266_START="--orbit --no-intro" "$D/run.sh" depart /tmp/c270_${TAG}_$i.log --c270-phase=resume > /dev/null 2>&1
    echo "p$i rc=$?"
  done
fi
