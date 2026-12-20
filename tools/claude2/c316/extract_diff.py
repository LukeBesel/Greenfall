#!/usr/bin/env python3
"""Extract fenced ```diff blocks from a report on stdin. Writes block N (1-based) or all blocks
concatenated (N=0) to stdout. Blocks without a '+++ ' header are skipped (prose excerpts)."""
import sys
n = int(sys.argv[1]) if len(sys.argv) > 1 else 0
blocks, cur, inside = [], [], False
for line in sys.stdin.read().splitlines():
    if not inside and line.strip().startswith("```diff"):
        inside, cur = True, []
    elif inside and line.strip() == "```":
        inside = False
        if any(l.startswith("+++ ") for l in cur):
            blocks.append("\n".join(cur) + "\n")
    elif inside:
        cur.append(line)
if n == 0:
    sys.stdout.write("".join(blocks))
elif 0 < n <= len(blocks):
    sys.stdout.write(blocks[n - 1])
sys.stderr.write("blocks=%d\n" % len(blocks))
