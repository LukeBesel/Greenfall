# Fable queue group 1 (Bot Fabricator) | handoff

Branch fable/verdance-F001-e200112, on codex/planet-one e200112c. One commit per task. Draft PR 153 shows the diff; it is for review only. Nothing was merged or published.

| ID | Commit | Game file changed | Result | Waiting on |
|---|---|---|---|---|
| F001 | 9dd4fcc | bot_fabricator.gd | payment, refund and order change in one step; refund blocked during handover | nothing |
| F002 | 5643b44 | none | fixed 300 Parts reserve leaves Tank Hill (320) and Lake Light (440) waiting for a full fleet when Parts are scarce | Codex and Lucas: the three-line reserve_for proposal in F002.md |
| F003 | c19c61a8 | bot_fabricator.gd | old Seedling or Drip orders become a Scoopie | nothing |
| F004 | 50f9c265 | none | no defect in 120 random trials | nothing |
| F005 | 9590cb06 | bot_fabricator.gd | levels already right; arm purchase made one step | nothing |

Total change to robots/fabricator/bot_fabricator.gd: see `git diff e200112c -- robots/fabricator/bot_fabricator.gd` (46 lines added, 7 removed). The worker on F006 to F010 edits the same file.

## To verify everything here

    for t in fable_001 fable_002 fable_003 fable_004 fable_005 bot_fabricator; do
      godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_$t.gd -gexit
    done
    godot --headless --path . res://tools/fable/f001/sweep.tscn -- --no-steam --depth=5 --hook-depth=4

## Not done

- The full suite (tools/run_tests.sh) and tools/check_planet_one.sh were not run on this branch.
- Nothing was checked on a Mac or with a save file written by the game.
- F002's income is a model. A measured Parts income per robot would settle whether the proposal matters in play.

## Reusable

- systems/fable/f001/hire_ledger.gd: attach to any BotFabricator in a check; check() lists what does not add up.
- tools/fable/f001/interleave.gd: add an action to OPS or a starting state to STARTS and both searches cover it.
- tests/test_fable_003.gd: _world, _continue and _held_driver set the line up as the game wires it.
