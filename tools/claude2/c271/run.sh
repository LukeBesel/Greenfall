#!/bin/bash
# usage: c271run.sh <logname> [extra gut args]
cd /home/user/wt/C271
export XDG_DATA_HOME=/tmp/xdg/C271/data XDG_CONFIG_HOME=/tmp/xdg/C271/config XDG_CACHE_HOME=/tmp/xdg/C271/cache
log=/tmp/c271_$1.log; shift
s=$(date +%s)
timeout 2400 godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_c2_271.gd "$@" -gexit > $log 2>&1
echo "exit $? wall $(( $(date +%s)-s ))s" >> $log
