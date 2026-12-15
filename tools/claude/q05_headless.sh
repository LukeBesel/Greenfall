#!/usr/bin/env bash
# [Q05] Headless runs (docs/qa/claude/q05.md): the late speed test at crew factors 0, 1, 2 (simulation
# cost), then rocket hops to bases 1-3 with a late crew, with and without --hop-skip (stutters after landing).
cd "$(dirname "$0")/../.."
L=docs/qa/claude/q05_logs
mkdir -p $L
for x in 0 1 2; do
  uptime > $L/h_late_crew_x$x.log
  timeout 580 godot --headless --path . -s res://tools/claude/q05_probe.gd -- --fresh --orbit --no-intro --bench --bench-late --bench-crew=$x --hitch --q05=bench >> $L/h_late_crew_x$x.log 2>&1
  uptime >> $L/h_late_crew_x$x.log
done
for cfg in "marks:1:8:--hop-skip" "x0:0:0:--hop-skip" "noskip:1:8:"; do
  IFS=: read name cx far skip <<< "$cfg"
  uptime > $L/h_land_$name.log
  timeout 590 godot --headless --path . -s res://tools/claude/q05_probe.gd -- --fresh --orbit --no-intro $skip --hitch --q05=land --q05-hubs=1,2,3 --q05-crew-x=$cx --q05-far-crew=$far >> $L/h_land_$name.log 2>&1
  uptime >> $L/h_land_$name.log
done
