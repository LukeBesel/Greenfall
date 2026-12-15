# Handoff · wave two F156, F157, F158 · 15 Dec 2026

Branch fable/verdance-F158-e263ed9, base codex/planet-one e263ed9a. New files only. Never merged, no PR. Worker: Claude Fable 5.2. F159 and F160 went to another worker (branch fable/verdance-F159-44b7733).

| ID | State | Report | What Codex decides |
| --- | --- | --- | --- |
| F158 | done | docs/fable/F158.md | One-line swap at robots/sphere/sphere_crew.gd:28 to systems/fable/f158/detour_guard.gd, or fold its three checks into yard_drive.gd |
| F156 | done | docs/fable/F156.md | Free or cap the junk view's heaps and wrecks when a cell leaves view (proposed diff not run) |
| F157 | done | docs/fable/F157.md | Nothing to wire. Side finding: a reload returns working robots idle with no job or claim |

Tests on this branch: test_fable_158 (9: 4 pass, 5 pending reproductions on shipped code), test_fable_156 (5 pass), test_fable_157 (8 pass). The full suite was not run. Nothing was measured rendered or on a Mac.

Leftover: stub branches fable/verdance-F104-3b4ba95 and fable/verdance-GF182-3b4ba95 hold no work and are marked released; a worker cannot delete branches, so Lucas or Codex should.

Not done and worth a next pass: F158 on real Verdance yard geometry and the real building group sizes; F156 planet-wide ceiling and frame cost of the kept heaps, and a re-run after any fix; F157 whether total value is conserved across the reload.
