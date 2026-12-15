# Handoff · F121 to F125 (recovery and district accounting)

15 Dec 2026. Fable 5.2 only. Base codex/planet-one `e263ed9a`. Branch
`fable/verdance-F121-e263ed9`. New files only; no existing file changed; no PR; nothing merged.
All five IDs are done. Each has docs/fable/FNNN.md with commands, numbers and a proposed diff.

| ID | Finding | Codex file for the fix |
|---|---|---|
| F121 | No two yards share a hex. `SiteManager.grow()` restores 2.5% of what its reach passes, differs with the clock, and gives the banks free hexes. | planet/sites/site_manager.gd |
| F122 | A yard's level always catches up once. A level change during a town build starts a second build: 2 or 3 towns on one pad. | planet/sites/site_prefab.gd |
| F123 | A strip one hex wide does not merge patches, but animals are planned on single cleaned tiles. | fauna/fauna_rules.gd |
| F124 | River trash is 89% out of Lumi's reach and never counted. Every tile `grow()` restores is green with the field still dirty; laid-out pieces stay on green ground. | planet/sites/site_manager.gd |
| F125 | Nothing is stuck for good. Lift I finishes no hex Lift 0 cannot; Lumi alone finishes 33 West Bank hexes. | story/objectives.gd (optional) |

## Run everything

```
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_121.gd,res://tests/test_fable_122.gd,res://tests/test_fable_123.gd,res://tests/test_fable_124.gd,res://tests/test_fable_125.gd -gexit
```

Pending tests are deliberate: each runs the game's own code against the rule and turns green by
itself once the fix is in (F121 one, F122 two, F123 two, F124 two). The full `tools/run_tests.sh`
was not run because no existing file changed.

## Decisions waiting on Lucas or Codex

1. How much ground should green by itself round a finished yard (F121, F124)?
2. Should the 1,098 bank hexes outside the home survey count for the planet % (F121, also F057)?
3. Should Lift Strength I finish some hexes (F125)?
4. Should a level-up that happened while Lumi was away be told on his return (F122)?

## Reusable

- `systems/fable/f121/real_world.gd`: the real Verdance globe, yards, banks and SphereField in
  about 4.5 s (`World.build(self, new_game, seed)`).
- `systems/fable/f121/recovery_ledger.gd`, `f124/shore_oracle.gd`, `f125/lift_audit.gd`,
  `tools/fable/f122/yard_rig.gd`.

## Housekeeping

`fable/verdance-stuck-search-3b4ba95` is an empty claim branch from before wave two reused the
ID; it can be deleted (the cloud session cannot delete branches).
