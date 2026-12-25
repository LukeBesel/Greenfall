# Anvil: "Engine Nine" and "The home light"

Two story chapters of about 20 minutes each. The first comes before 15% clean, the second is the end of
Anvil's story, on the way to the end of the game. Neither is cleaning or waiting: Lumi works machines.

## What both share

| File (planet/planets/anvil/) | What it does |
| --- | --- |
| `foundry_trail.gd` | The node the card asks (group `planet_trail`). Hands a route step on by its `"trail"`: `rail` or `cast`. `ctx` = the globe's grid, terrain, cells, hubs, keep_out. |
| `machine_seat.gd` | Lumi at the controls: `sit(machine, opts)`, `axis()`, `pressed()`, `held()`, `say()`, `set_keys()`, `look_at_part()`, `turn_view()`, `stand(at, fwd)`. |
| `tools/anvil_chapters_preview.gd` | `--anvil-chapter=rail` or `cast`: plays a chapter to its end, headless, and saves and loads in the middle. |

A chapter is a `Node3D` with `setup(trail)`, `trail_site(def)`, `trail_target(def)`, `trail_press(def)` and
`trail_play(def, delta) -> bool`. The last one is the test player: it works the machine only through
`seat.bot_axis` and `seat.bot_press()`, never by setting the result, and returns true while Lumi sits.

Rules for both:

- Keys: walking keys (left stick), E (A) and the drop key (Q, B) to leave. Nothing else. The strip over
  the hotbar shows them, with the words of what they do now.
- Nothing is timed and nothing can be lost. A mistake is undone by doing it again.
- One thing to do at a time, always marked: the card, the marker, the prompt and the machine agree.
- State is in `GameState.flags["anvil_nine"]` / `["anvil_light"]`, progress in the step's stat. Numbers
  come back from a save as floats. After a load Lumi stands beside the machine and everything is where it was.
- Numbers live in `nine.json` and `light.json` beside the code. Text goes through `tr()`.
- Nothing of a chapter is seen before its first step is near (3 steps), and it stays after its end.
- The counting robot is never seen or heard. Only WREN speaks, tired, kind and dry, without "!".

## 1. Engine Nine (`"trail": "rail"`, after base 12, before `anvil_cutters6`)

The rail office lists eight engines. The fresh wheel tracks at Roundhouse End belong to a ninth. The
counting robot was told to report every garden; he took soil, water and pots out to them instead, at
night, with an engine that is in nobody's books. His last train still waits, half made up.

The track is new, down the free middle (`AnvilOutskirts.place`, side 0) of the ways between bases: site
17 (Roundhouse End) to 12 (Kiln Street), 2.0 km, then 12 to 4 (Slagback Quarry), 3.1 km.

| Step id | Stat, target | What Lumi does |
| --- | --- | --- |
| `anvil_nine_wake` | `anvil_nine_ready` 3 | Opens the shed's doors, puts the fuse in, lets the brake off. Then he sits in the cab. |
| `anvil_nine_shunt` | `anvil_nine_made` 4 | Makes up the train in the order on the waybill: soil, water, saplings, glass. Three sidings; one holds two wagons the wrong way round, one is empty for the swap. |
| `anvil_nine_run1` | `anvil_nine_way1` 10 | Drives to Kiln Street. The plough throws the trash aside. A pipe lies over the rails: couple to it and pull it off. A stop signal: set the points. |
| `anvil_nine_pots` | `anvil_nine_pots` 3 | At the potters' platform he stops each time with the flat wagon's next bay under the loader. |
| `anvil_nine_water` | `anvil_nine_tank` 1 | Halfway to the quarry he stops the tank wagon under the water crane and fills it. |
| `anvil_nine_run2` | `anvil_nine_way2` 10 | Drives on to Slagback Quarry; a downhill with a heavy train, a second set of points. |
| `anvil_nine_deliver` | `anvil_nine_left` 5 | The turntable at the quarry: turn it to the garden track each wagon is for and push it in. |
| `anvil_nine_book` | `anvil_nine_book` 1 | Reads the driver's book in the cab. The gardens light up along the terraces. |

Files: `engine_nine.gd` (the chapter), `rail_line.gd` (tracks, points and the train on them: pure, no
scene), `rail_land.gd` (the track, sidings and platforms on the globe, the plough, keep-out),
`rail_props.gd` (every model), `nine_words.gd`, `nine.json`.

Driving: W and S are the throttle, forward and back; let go and it rolls out gently. A and D choose the
way at the next points, which show an arrow on the ground. Wagons couple by a soft touch, E lets go of
those behind the marked coupling. Top speed 13 m/s alone, 11 with a train, 3 in the yards. Touching too
fast only stops the engine with a clank.

## 2. The home light (`"trail": "cast"`, after `anvil_count`)

The Pour's furnace is turned down and its power is ours. WREN has plans for one more mast: a light the
Cradle can steer by. It needs five rings, one of each planet's metal, and each planet has sent some.

The casting yard, about 44 by 30 m, stands on level ground beside The Pour (site 7).

| Step id | Stat, target | Metal | New in it |
| --- | --- | --- | --- |
| `anvil_light_yard` | `anvil_light_open` 3 | | Pulls the covers off the crane, the furnace and the moulds. |
| `anvil_light_copper` | `anvil_light_r1` 4 | Copper from Bellford's bridge | The four parts of a casting: load, heat, pour, lift. |
| `anvil_light_glass` | `anvil_light_r2` 4 | Glass from Ochre's mirrors | Low even heat; the crane picks among wrong crates. |
| `anvil_light_bronze` | `anvil_light_r3` 4 | Sea bronze, Tidewell | A recipe: three of copper, one of tin. Two pour holes. |
| `anvil_light_cold` | `anvil_light_r4` 4 | Cold pipe from Rime | It must cool evenly: open the four vents as the colours show. |
| `anvil_light_steel` | `anvil_light_r5` 4 | Anvil's own steel | The big ring: the mould turns while he pours. |
| `anvil_light_on` | `anvil_light_lit` 1 | | Lifts the lamp onto the mast and throws the switch. |

After each ring that planet answers on the radio. The end: the light goes on over the red ground, five
colours become one white, and the ones who sent metal see it. It must not spend the moment at 100% (the
last furnace goes out, finish_scene.gd) or the homecoming at five clean planets.

Files: `home_light.gd` (the chapter), `cast_crane.gd`, `cast_furnace.gd`, `cast_ladle.gd` (the three
machines), `cast_props.gd` (every model), `light_scene.gd` (the end), `light_words.gd`, `light.json`.

## 3. Night shift (`"trail": "night"`, after base 4, before base 5)

Furnace Row is awake, but dark at night. The company switched the workers' streets off first; only the
head office kept its light. Lumi brings the current back. Two new kinds of play:

- **Cable.** Lumi takes the end from a drum and walks; the cable pays out behind him, lies on the ground
  and runs round corners. E hangs it on a pylon, which holds it up and frees him. A drum has only so many
  metres (the words say how many are left): the way must be chosen. E at the last pylon takes the cable
  down again; Q lays the end on the ground. Nothing is lost.
- **The board.** Lumi sits at the substation's board: A and D pick a switch, E closes or opens it. A large
  needle shows the load. Motors pull hard for a few seconds when they start, lamps don't. Too much, and
  the main breaker opens with a clunk; the switches stay as they were set and he tries again.

| Step id | Stat, target | What Lumi does |
| --- | --- | --- |
| `anvil_night_fuses` | `anvil_night_ready` 3 | Finds the substation outside Furnace Row (site 2) and puts three fuses in. |
| `anvil_night_line1` | `anvil_night_hung1` 3 | Learns the cable: three pylons to the canteen street. |
| `anvil_night_street` | `anvil_night_lit1` 3 | Learns the board: three lots of lamps, one of which is a pump. |
| `anvil_night_line2` | `anvil_night_hung2` 5 | The brick houses: the obvious way is too long for the drum. |
| `anvil_night_share` | `anvil_night_lit2` 5 | Five consumers on one board; the order matters. |
| `anvil_night_line3` | `anvil_night_hung3` 5 | The dance hall: two drums joined at a box, round a slag heap. |
| `anvil_night_on` | `anvil_night_on` 1 | The main switch at dusk. Lamps come on street by street; far away, the one lit window blinks twice. |

Files: `night_shift.gd` (the chapter), `night_cable.gd` (the cable: pure), `night_board.gd` (the current:
pure), `night_props.gd` and `night_lamp_props.gd` (every model), `night_words.gd`, `night.json`.

Its ground is held from the start, long before it is laid out: `hooks.gd` calls `night_shift.gd`'s
`hold_ground(ctx)` before the land round the bases is planned. `night.json` `"free"` are the areas where that
land (`anvil_outskirts_field.gd`) puts nothing but its rails, main and road; the hut, drums, fuses and pylons
also go into the junk keep-out, so the ball run and the outposts find other ground.

A save from before this chapter was in the route: the steps are `"joined"`, so who already had
`anvil_hex60` keeps his place on the card. The substation still stands there and can be played at any time.
