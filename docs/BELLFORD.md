# Bellford and the Wend (start city, Verdance)

Lucas, 8 Dec 2026: the start city is a real town split by a river; clean and unlock a bridge to reach
the far side; both sides cleared give the parts for the short rocket that fails.

## What is in the game
- **The river** (`planet/bellford/bellford_river.gd`, `data/bellford.json` "river"): cut into the
  survey before the terrain is built, new games only (save key `orbit.bellford`; 0 = no river, old
  saves keep their ground). It runs `offset_m` past the start pad, parallel to the way the nearest lake
  lies (it flows into it), straight round the bridge, bending further out, and stops short of other
  bases. Floating trash on it (`junk`). `--no-river` builds a new game without it (before frames).
- **Two banks** (`planet/bellford/bellford.gd`): land hexes within `city_r_m` of the pad, split by the
  river. West = the pad's side; east = across the bridge, plus the east bank's own town.
  `Bellford.share("west"|"east")` is the cleaned part (water and hub ground left out).
- **The east bank's town** (`TownOutskirts._east_town`, config "east_town"): an old main-street core
  round `BellfordRiver.east_core` and streets of detached houses round it. The hinterland keeps off it.
- **The Wend Bridge** (`planet/bellford/bellford_bridge.gd`): broken (middle span in the river,
  barriers on both stubs) until repaired at the repair spot on its west end: E, `bridge.cost` (Parts),
  allowed once the west bank is `bridge.west_share` clean. Repaired, the deck is land for Lumi
  (`Patch._water_at` asks `Bellford.deck_at`) and its colliders carry him over.
- **Flags** (GameState.flags, saved): `bellford_bridge_fixed`, `bellford_banks_clean` (both banks at
  `banks_goal`; the crash-rocket thread builds the short rocket on it). Stat `bellford_bridge` += 1 on repair.

## Static API (for goals, story, rocket)
`Bellford.active()`, `Bellford.share(bank)`, `Bellford.bridge_fixed()`, `Bellford.repair_spot()` (world
point), `Bellford.on_east(world_point)`, `Bellford.deck_at(world_point)`, `BellfordRiver.live` (geometry).

## Checks and dev flags
- `--walk-bellford` (headless, `-- --fresh --orbit --no-intro`): broken bridge blocks, early E refused,
  E repairs with real keys, Lumi crosses and comes back, flag in the save. `[walk-bellford]` lines, exit 1.
- `tests/test_bellford.gd`: geometry, pad town dry, straight at the bridge, span covers the water, same
  river every build, east town across the river.
- `--bellford-report` (`[bellford]` lines), `--bellford-fix`, `--bellford-at=bridge|east|west`,
  `--bellford-view=side|high|deck|east` (fixed camera, rendered), `--bellford-clip` (repair and walk
  over, then quit; with `--write-movie`).

## The flow: Bellford to the crash (15 Dec 2026)
- **Cards** (`data/objectives.json`, flow "bellford"): after base 2, `bank_west` (west bank at
  `bridge.west_share`), `bridge` (flag `bellford_bridge_fixed`), `banks` (both banks at `banks_goal`),
  `shuttle` (the short rocket, built on the home pad), `hub_fly_2` ("Launch the rocket", `crash: 2`),
  `hub_wake_2` (crash lines), `repair` (flag `rocket_repaired`), then the old hops. Card type `bank`
  reads `Bellford.bank_value` and shows "x% / y%"; the beam goes to the bridge's near end while Lumi
  is on the wrong bank. Chapters "The bridge" and "Too heavy to leave" (`data/chapters.json`).
- **The failed rocket** (`story/crash_rocket.gd`, `data/crash_rocket.json`): E at the pad on the crash
  step calls `OrbitSites.launch_crash()`; `HubHop.crash` sags the flight, coughs the plume, WREN's two
  air lines, then a hard landing at the second base and the wreck look (`ShipModel.COND_WRECK`).
  E at the wreck patches it for `repair_cost` once its Parts are found (COND_PATCHED, flag
  `rocket_repaired`). Fitted pieces show from `rocket_piece_<id>` flags.
- **Robots** (`robots/sphere/sphere_crew.gd`): leave east-bank hexes alone while the bridge is down
  (`Bellford.cut_off`); once fixed, routes split at the bridge (`_bridge_split`), the river hexes
  under the deck count as passable (`Bellford.crossing`) and bots ride the deck (`Bellford.deck_above`).
- **Old saves**: saves from before 15 Dec that are past base 2 keep the walk to Garden Row
  (`flags.walk_flow`, `Objectives.walk_flow()`, `walk_flow` overrides in objectives.json); older
  ones move onto the new chain. Saves with no river count the river steps done; other planets drop them.
- **Autoplay** (`tools/autoplay.gd`): cleans the bank it needs, repairs the bridge, launches the crash,
  patches the wreck (state 6), and prints `bellford west/east %` every minute.

## Not done yet
TargetReach / city-walk audits do not know the bridge (east-bank targets count as cut off until it is
repaired). Robots' play area (18 rings) does not reach the whole east bank.
