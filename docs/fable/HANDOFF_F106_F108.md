# Handoff · F106, F107, F108 (neighbour cleanup versus explicit orders)

15 Dec 2026. Fable 5.2 only, no helper agents. Base codex/planet-one `3b4ba95d`. Branch
`fable/verdance-F106-3b4ba95`. New files only; nothing wired, merged or published. The dispatch
functions these reports read are unchanged on codex/planet-one `53e9d81`.
F109 and F110 were handed to another worker and are not claimed here.

| ID | Finding | Prototype | Tests |
|---|---|---|---|
| F106 | A far painted area still stands untouched up to 29 min while a cleaner sweeps beside a finished patch | `systems/fable/f106/bounded_service.gd`: 90 s bound, soonest cleaner, sweep owed and repaid | 11 |
| F107 | One painted tile makes every cleaner drop its tile; the order goes in roster order | `systems/fable/f107/order_response.gd`: one answerer per tile, in one frame | 6 |
| F108 | "Area clean!" is lost (never doubled) across Continue in two cases | `systems/fable/f108/completion_ledger.gd`: one saved key | 6 |

All three diffs are for `robots/sphere/sphere_crew.gd` and are written out at the end of each
report (`docs/fable/F106.md`, `F107.md`, `F108.md`). F106 changes `_completed_patch` and `tick`;
F107 `set_zone_cell` and `_assign_zones`; F108 `to_dict` and `from_dict`. They do not overlap.

Run everything (about 80 s):

```
godot --headless --path . -s addons/gut/gut_cmdln.gd \
  -gtest=res://tests/test_fable_106.gd,res://tests/test_fable_107.gd,res://tests/test_fable_108.gd -gexit
```

Not run: `tools/run_tests.sh`, `tools/check_exit.sh`, anything rendered or on a Mac.
Decisions for Lucas or Codex: the 90 s bound and more driving per tile (F106); finishing a tile
that needs 20 s or less before answering (F107); one added save key, or announcing nothing when an
erase splits off a finished half (F108).
The branch `fable/verdance-F102-3b4ba95` holds only a released stub and can be deleted.
