#!/usr/bin/env bash
# F019: every combination of optional buying, protected funds and the automatic line on the
# six-yard pacing model, then each soft lock replayed with one reachable recovery action.
set -euo pipefail
cd "$(dirname "$0")/../../.."
python3 tools/fable/f019/lock_search.py --check
