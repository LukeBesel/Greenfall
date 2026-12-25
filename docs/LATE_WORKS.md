# Late works: big things to buy when the money piles up (planets 2 to 5)

Every planet after Verdance has three **works**, bought in stages with the planet's own money once all of
its bases are awake: a giant landmark, a grand base upgrade and a ride for Lumi. They change the world where
the player sees it. They are not needed for the story (but for the first stage of Rime's Ice Run, which its last chapter asks for: `planet/planets/rime/tales/wish.gd`), never counted in the 100%, raise no income and have
no timer. Prices, places, names and texts are in `data/late_works.json`; the rules are in
`systems/late/late_works.gd`.

## A model (`planet/late/<planet>/<work>.gd`)

`extends RefCounted`, no `class_name`, preload what you need by path.

```gdscript
static func build(stage: int, opts: Dictionary) -> Node3D
```

- `stage` 1 to N: the work with that many stages bought. A stage must look finished in itself, not half missing.
  Later stages may replace things of earlier ones.
- Local space: metres, +Y up, origin on the ground in the middle of the work, **+Z faces the base's yard**. The
  ground falls away a little (the planet is round) and is uneven by up to 0.6 m: carry footings 1.5 m down.
- `opts`: `low` (bool, Low quality: fewer triangles, no lights beyond two), `seed`, `ground` (Callable, a local point -> the real
  ground's local y there; missing in the viewer): for loose things far from the middle, such as lanterns under a flight.
- Things that are new in this stage go under a child node named `New` (the purchase film raises it); the rest
  directly under the root.
- What stands solid gets a collider from its mesh (`SitePrefab.collision_for`); `set_meta("no_collide", true)`
  on a MeshInstance3D leaves it out. Walkable floors and ramps must be real geometry with slopes under 35 degrees.
- The root may have a script with these optional methods:
  `set_night(k: float)` 0 day to 1 night, called when it changes; `film_cams() -> Array` of
  `[from: Vector3, look_at: Vector3, seconds: float]` in local space for the purchase film.
- Metas on the root: `console` (Vector3, where Lumi stands to buy the next stage, on open ground on the +Z
  side), `top` (Vector3, the highest point).
- Looks: realistic materials, the planet's palette, no gold rings, calm effects, nothing that resembles a known
  character or building. Use the art kit (`art/kit/`, docs/ART_KIT.md) and the planet's own props and shaders.
  Shape first: it must read from 300 m away and hold up from 5 m.
- Budget per work at its last stage: 40 draw calls, 120k triangles, 6 lights without shadows. Building it may
  not take over 250 ms: merge parts into one mesh per material, use MultiMesh for repeats.
- Everything the player reads goes through `tr()`.

## A ride (`systems/late/late_ride.gd`)

A work whose model root has `ride_path() -> Curve3D` and `ride_lift() -> Array[Vector3]` (local space: where Lumi
gets on at the bottom, points on the way up, the top) can be ridden. Optional: `ride_car() -> Node3D` (what he sits
in or on), `ride_lift_car() -> Node3D` (what carries him up), `ride_lift_cam(k) -> Vector3` (where the camera is
on the way up, k 0 to 1), `ride_speed() -> Dictionary` (min, max, gravity, drag, friction, end), `ride_look() -> Dictionary`
(distance, pitch, fov, ahead, pipe), `ride_bank(s) -> float`, `ride_prompt() -> String` (already through `tr()`) and
`ride_at(s, speed, on)` (every frame of the way down). The head of `late_ride.gd` has the details. E at the start takes Lumi up and down the path; the camera chases him. E or Esc ends it early at the end of
the path. Lumi's save place during a ride is its start.

## Look at a model without the game

```
tools/late_view.sh MODEL_SCRIPT OUT_DIR STAGES CAMS [extra flags]
tools/late_view.sh planet/late/ochre/night_sun.gd /tmp/shots 1,2,3,4 "far:180,8,20;play:22,14,10" --night=1
```

A cam is `name:distance,pitch,yaw[,x,y,z]` in degrees and metres, looking at `x,y,z` (default: half the
height). yaw 0 looks from +Z, the yard's side. Pictures: `OUT/s<stage>_<cam>.png`; the log prints draw calls,
triangles and build time. Flags: `--night=1`, `--low=1`, `--planet=ochre`.

## Checks and pictures

`tools/walk_late_works.gd` buys everything in the real game; its head lists the commands (every purchase, reload,
a crash in a purchase film, a trip to another planet, the rides, pictures and clips). `tools/late_ride_test.tscn`
runs a ride on round test ground. `tests/test_late_works.gd` checks the data and the rules.

## Tidewell, Rime, Anvil
Built like Ochre's, nine works, all in `data/late_works.json`; models in `planet/late/<planet>/`.

- Several of them use Ochre's helpers (`night_sun_geo.gd`, `palm_house_geo.gd`, `palm_house_plants.gd`, `palm_house_leaf.gdshader`): keep those.
- Bases stand on a flat plateau about 130 m wide, then the globe curves away. A model that reaches further asks `opts.ground` for the real height (see `kite_flight.gd`).
- Keep free on Tidewell: `Museum.ground("tidewell")`, the Pan Light, the mail boat's landing and lane, the bund of the home yard.
- Rime's prices count 4M Ice a minute, from three minutes of one play. Look again after a longer one. The Ice Run's first stage is 15M, because the last chapter asks for it: a test player has 26 to 49M around the time the last base wakes, but one bought a robot for 39M just before and had 5M left.
