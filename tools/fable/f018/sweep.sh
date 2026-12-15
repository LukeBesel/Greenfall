#!/usr/bin/env bash
# F018: seeded stress of the 15% gate on the six-yard pacing model. Prints the tables in
# docs/fable/F018.md and exits non-zero if a check fails. Usage: tools/fable/f018/sweep.sh [seeds]
set -euo pipefail
cd "$(dirname "$0")/../../.."
python3 tools/fable/f018/gate_stress.py --seeds "${1:-300}" --check
