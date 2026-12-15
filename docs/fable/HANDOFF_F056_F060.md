# Handoff · F056 to F060 (Juno signal and command logic, second half)

Branch `fable/verdance-F056-96cf7d7`, base `96cf7d7` (codex/planet-one). Branch only, no PR, never
merged. The first commit is F051 (`3eb44db`) cherry-picked unchanged from
`fable/verdance-F051-c8b2c21`; F052 to F055 live on that branch and are not here.

| ID | Commit | Code | Report |
|---|---|---|---|
| F056 | 428da0d, a45189a | `systems/fable/f056/signal_network.gd`, `tools/fable/f056/reach_report.gd` | `docs/fable/F056.md` |
| F057 | f6665ae | `systems/fable/f057/region_query.gd` | `docs/fable/F057.md` |
| F058 | 6c5ea4b | `systems/fable/f058/route_simplifier.gd`, `tools/fable/f058/route_check.gd` | `docs/fable/F058.md` |
| F059 | 087191a, c274d53 | `systems/fable/f059/swarm_assign.gd`, `tools/fable/f059/dispatch_sim.gd` | `docs/fable/F059.md` |
| F060 | this commit | `systems/fable/f060/signal_session.gd`, `tools/fable/f060/session_faults.gd` | `docs/fable/F060.md` |

Nothing is wired into the game. Every report ends with a proposed diff for the owning file.

## Run everything

```
godot --headless --path . -s addons/gut/gut_cmdln.gd -gexit \
  -gtest=res://tests/test_fable_051.gd,res://tests/test_fable_056.gd,res://tests/test_fable_057.gd,res://tests/test_fable_058.gd,res://tests/test_fable_059.gd,res://tests/test_fable_060.gd
```

The full `tools/run_tests.sh` was not run.

## Decisions waiting on Lucas and Codex

1. How far two base masts link (F056). 1,550 m proposed; at 1,100 m Signal Heights goes dark
   when Lumi leaves it on the older layout.
2. Whether the 1,098 bank hexes outside the home survey should count for the planet % (F057).
3. Whether the Command view sends several workers in one go. Only then is F059 worth wiring.
4. A saved field for the session's known hexes and orders (F060), saved with exact positions.

## Things a later session should know

- Two Verdance layouts are in players' hands. A test that builds `OrbitPlanet` without setting
  `shore_v` and `bellford_v` gets the older one with no river. F056's first run made that mistake.
- The real globe's bases, river and banks are ready about 3 s into `OrbitPlanet.build()` in the
  `before_field` callback; none of these tests wait for the rest of the build.
- A lambda captures a packed array or a reassigned variable by value. World state the callables
  must keep seeing goes in an `Array` or a `Dictionary` changed in place.
- F058 costs 62 ms a route on average in GDScript. It is a once-per-destination job.
- Not covered anywhere here: building footprints as blocked ground (F058), other planets, real
  town street junctions, cost inside the running game.
