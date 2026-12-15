# Handoff: F134 and F135 (CD collection, wave two)

Thread "Work Fable queue from F006", 15 Dec 2026. Base `codex/planet-one` 44b7733, branch
`fable/verdance-F134-44b7733`. New files only, nothing merged, no PR. The earlier work of this
thread (F006 to F010, F035, F062) is on `fable/verdance-F006-96cf7d7` with its own handoff.

| ID | State | Files | Waiting on |
|---|---|---|---|
| F134 | done | `systems/fable/f134/first_cd_replay.gd`, `tests/test_fable_134.gd`, `docs/fable/F134.md` | Codex: one condition in `Tunes.first_cd_playing` (diff in the report); the card refresh during a pause is a presentation choice |
| F135 | done | `systems/fable/f135/song_supply.gd`, `tests/test_fable_135.gd`, `docs/fable/F135.md` | Lucas or Codex: reorder Verdance `cd_sites` (A) or skip the bonus track in `Treasures.cds` (B); check old saves that already cleaned Stack Works |

Run one file: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_134.gd -gexit`
(Godot 4.7.2, after `godot --headless --import --path .`). Both test files stand a manual
`TunesDirector` in under `Audio` by name so `Tunes.director()` finds it, and put the real one
back afterwards. `test_overlap_timelines_today` in F134 asserts the counterexample exists and
will fail, by design, once the headline rule is fixed.

Not run: the full suite, `tools/check_exit.sh`, anything on screen.
