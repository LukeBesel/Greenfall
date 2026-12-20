#!/usr/bin/env bash
# X001: tools/opus/x001/run.sh write|read <case> <tag>   (case: islet|islet_nosled|land|lake|foot)
# write makes save dir x001_<case> under /tmp/x001_run/<case>; read copies it to <case>_<tag> first,
# so every read starts from the same untouched save.
set -eu
ph="$1"; c="$2"; tag="${3:-w}"
src="/tmp/x001_run/$c"
g="/home/claude/bin/godot --headless --fixed-fps 120 --path /home/claude/x001 -s res://tools/opus/x001/probe.gd --"
if [ "$ph" = write ]; then
  x="$src"; rm -rf "$x"; mkdir -p "$x"/{d,c,f}
  export XDG_DATA_HOME="$x/d" XDG_CACHE_HOME="$x/c" XDG_CONFIG_HOME="$x/f"
  timeout 1200 $g --fresh --orbit --no-intro --orbit-sled=1 --save-dir=x001_$c --x001-phase=write --x001-case=$c > "$x/write.log" 2>&1 || echo "exit $?"
  grep -h "\[x001\]" "$x/write.log"
else
  x="/tmp/x001_run/${c}_$tag"; rm -rf "$x"; cp -a "$src" "$x"
  export XDG_DATA_HOME="$x/d" XDG_CACHE_HOME="$x/c" XDG_CONFIG_HOME="$x/f"
  timeout 1200 $g --orbit --no-intro --save-dir=x001_$c --x001-phase=read --x001-case=$c ${X001_EXTRA:-} > "$x/read.log" 2>&1 || echo "exit $?"
  grep -h "\[x001\]\|\[unstrand\]\|SCRIPT ERROR\|Parse Error" "$x/read.log" | head -40
fi
