# Handoff F176-F180

Branch `fable/verdance-F176-4f5366d`, base codex/planet-one 4f5366d, new files only, nothing merged.

- F176 done, b39d812: docs/fable/F176.md
- F177 done, e754f7d: docs/fable/F177.md
- F178 done, the commit that adds this file: docs/fable/F178.md
- F179, F180: NOT done here; the files are claim stubs. Another worker finished both on
  `fable/verdance-F178-a01aff73` (4c1b6f4, 3917d3f). Use those. That branch also has an F178 with the
  same file names, so take files from one branch or the other, never merge both.

Stopped 22 December 2026: the queue is no longer active; code work moved to `team/lead`.
On team/lead 5f9b9e02 the clean-patch completion test reads the same as on this base, so F178 probably
applies there. That is from reading, not from a run. `_free_target` has changed there; check it again.
Never run on this branch: full suite, tools/check_exit.sh, anything on screen.
