# Handoff: F061, F063 (done), F064, F065 (released)

Branch `fable/verdance-F061-702069b`, base `codex/planet-one` 702069bc. Never merged. No game
file is changed on this branch; everything is under `systems/fable/`, `tools/fable/`,
`tests/test_fable_06x.gd` and `docs/fable/`.

| ID | State | Where |
| --- | --- | --- |
| F061 | done | docs/fable/F061.md, tests/test_fable_061.gd (8 tests) |
| F062 | done by another worker | fable/verdance-F006-96cf7d7, ecc8142 |
| F063 | done | docs/fable/F063.md, tests/test_fable_063.gd (8 tests) |
| F064 | not started, free to take | real_ground.gd already gives dry path lengths between bases |
| F065 | not started, free to take | |

## Waiting on Codex or Lucas

1. `bellford.gd` `crossing_task()`: one line so older river profiles are not sent back west
   (F063.md). Flip `test_older_river_profiles_are_sent_back_west_today` and
   `test_an_older_river_profile_is_sent_back_over_the_river` when it lands.
2. `far_yard.gd` `rocket_wanted()`: one line so a woken Garden Row never waits on the river
   (F061.md, finding 2).
3. `bench_tiers.gd` `tier()`: grant an inferred tier's research (F061.md, finding 3; very old
   saves only).

## Reusable

- `systems/fable/f061/story_rig.gd`: the story to the first rocket on the game's own goal code,
  with snapshot, restore and Continue. `town_script` takes a Bellford subclass to try a rule.
- `tools/fable/f061/quest_search.gd` and `run.tscn`: the bounded state search and its reports.
- `systems/fable/f061/real_ground.gd`: the real starter ground and river in about 5 s.

## Not run

The full suite and `tools/check_planet_one.sh` were not run on this branch (it adds files only).
On the F001 branch the full suite's 55 failures in 11 files are the same on the untouched base.
