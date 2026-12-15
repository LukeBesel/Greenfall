# Handoff · F106, F107, F108 (neighbour cleanup versus explicit orders)

15 Dec 2026. Fable 5.2 only, no helper agents. Base codex/planet-one `3b4ba95d`. Branch
`fable/verdance-F106-3b4ba95`. New files only; nothing wired, merged or published. The dispatch
functions these reports read are unchanged on codex/planet-one `53e9d81`.
F109 and F110 were handed to another worker and are not claimed here.

| ID | Finding | Prototype | Tests |
|---|---|---|---|
| F106 | A far painted area still stands untouched up to 29 min while a cleaner sweeps beside a finished patch | `systems/fable/f106/bounded_service.gd`: 90 s bound, soonest cleaner, sweep owed and repaid | 11 |
| F107 | One painted tile makes every cleaner drop its tile; the order goes in roster order | `systems/fable/f107/order_response.gd`: one answerer per tile, in one frame | 6 |
| F108 | "Area clean!" was lost (never doubled) across Continue in two cases on 3b4ba95. **Fixed by Codex in 44b7733**: 0 of 1,500 traces differ there | none (prototype removed as superseded); model and search kept in `tools/fable/f108/` | 5 (regression for 44b7733) |

The F106 and F107 diffs are for `robots/sphere/sphere_crew.gd` and are written out at the end of each
report (`docs/fable/F106.md`, `F107.md`, `F108.md`). F106 changes `_completed_patch` and `tick`;
F107 `set_zone_cell` and `_assign_zones`. They do not overlap. F108 needs no diff.

Run everything (about 80 s):

```
godot --headless --path . -s addons/gut/gut_cmdln.gd \
  -gtest=res://tests/test_fable_106.gd,res://tests/test_fable_107.gd,res://tests/test_fable_108.gd -gexit
```

Rerun on codex/planet-one `44b7733` (files copied onto it, not committed there): 22 of 22 tests of
the three files pass; the F106 and F107 findings stand on that head.

Not run: `tools/run_tests.sh`, `tools/check_exit.sh`, anything rendered or on a Mac.
Decisions for Lucas or Codex: the 90 s bound and more driving per tile (F106); finishing a tile
that needs 20 s or less before answering (F107); whether erasing a tile should announce a finished
half at all (F108, a rule question only).
The branch `fable/verdance-F102-3b4ba95` holds only a released stub and can be deleted.
