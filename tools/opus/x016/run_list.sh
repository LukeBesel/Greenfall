#!/usr/bin/env bash
# X016: run test_opus_NNN files one after another; logs in $LOGDIR (default /tmp/x016_logs)
here=$(cd "$(dirname "$0")" && pwd); L=${LOGDIR:-/tmp/x016_logs}; mkdir -p $L
for n in "$@"; do s=$(date +%s); "$here/run_one.sh" $n > $L/$n.log 2>&1; rc=$?
echo "$n rc=$rc $(( $(date +%s)-s ))s $(grep -E '^(Passing Tests|Failing Tests|Risky/Pending|Asserts)' $L/$n.log | sed 's/  */ /g' | tr '\n' ' ') errs=$(grep -c 'SCRIPT ERROR\|Parse Error' $L/$n.log)"; done
