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

## Not done yet
Robots and autoplay do not path over the bridge; TargetReach / city-walk audits do not know the
bridge (east-bank targets count as cut off until it is repaired).
