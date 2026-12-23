# Ochre

## Pace

Measured 23 December 2026 on build `76c06353`, headless, the autoplay bot (`tools/autoplay.gd`), game
minutes at `--time-scale=8`. One run per row unless it says otherwise. Rerun with
`tools/ochre_pace.sh` (below).

### What was asked

A 45 minute `--autoplay` run on Ochre was reported at 27 tiles and 17,300 Glass, against 901 on
Rime and 1,951 on Anvil, and the cause was thought to be junk density. Ochre needs about 830 tiles
for the 15% that opens the next planet (829 counted in the run that got there).

### What the runs showed

The slow number came from how the test lands on Ochre, not from Ochre's junk.

| Run (45 game minutes unless noted) | Tiles | Glass earned | First tile | Base 2 awake | Base 3 awake |
|---|---:|---:|---:|---:|---:|
| Verdance from a cold start, same bot (reference) | 45 | about 27,000 | 6.0 min | not in 135 min | no |
| Ochre, test landing as it was (no ship, bare tools), density 1.25 | 55 | 38,300 | 2.0 min | never | never |
| Ochre, with the ship (`--rocket`), bare tools, density 1.25 | 82 | 37,300 | 2.0 min | 37.9 min | no |
| Ochre, with the ship, bare tools, density 0.8 | 82 | 39,300 | 2.0 min | 37.9 min | no |
| Ochre, with the ship and Lumi's tools from Verdance, density 1.25 | 234 | 91,400 in hand (earned not logged at 45) | 0.7 min | 16.4 min | 24.9 min |

The last row carried on until Ochre was 15% clean: **93.9 game minutes, 829 tiles, 1,042,000 Glass
earned, 5 bases awake, 27 robots, no robot stuck.** Tiles along the way: 6 at 5 min, 16 at 10,
49 at 20, 113 at 30, 234 at 45, 354 at 60, 746 at 90. The bot never gets lost and never stops to
look around, so a person is slower: about 2.5 hours is a fair reading of this run.

Three things made the first measurement slow:

1. **No ship.** `--planet-start=ochre` gives the arrival kit but not the rocket Lumi arrived in
   (`OrbitSites.rocket_unlocked()` is false, a real arrival sets `GameState.orbit.rocket_owned`).
   The card says "Fly to the next base" from minute 5 and the bot can never do it, so only the home
   base's three Scoopies and Lumi clean for the whole run. On Ochre almost all cleaning past the
   first half hour comes from woken bases (each cleans its own region while Lumi is away,
   `planet/sites/base_keepers.gd`) and from the bigger crews that higher base levels allow.
2. **Bare tools.** Lumi's own upgrades travel between planets (`data/upgrades.json` `travels`,
   `CradleMode.restore_locker`), but the test landing starts with none: a 12-unit chest and the
   slowest scoop. Bare-handed, the six tiles a far base asks for take Lumi about 22 minutes; with
   tools from Verdance they take 5 to 7.
3. **Junk density does nothing to the pace.** `planet/orbit/sphere_field.gd` lays
   `DRAW_PIECES x density` pieces on a tile, then scales their volumes so every tile holds the same
   407 units (`FLAT_HEX_VOL`). More pieces are each lighter. Robots work in units, woken bases in
   whole tiles. Changing density from 1.25 to 0.8 changed nothing that the run-to-run noise does
   not also change (82 tiles both times, Glass within 5%).

Two data facts found on the way (both in shared files, neither changes the pace):

- The density the game uses is **1.25** (`data/planets.json` `ochre.look.junk.density`). The 1.6 in
  `data/planet_looks.json` is overridden by it, and `ochre.pieces_mult` 1.6 is not read on the globe.
- The same `look.junk` block sets `biome` to `dust_dunes`, so the globe draws the shared Dust Dunes
  junk set. `planet/planets/ochre/junk_biome.json` (drill bits, ore sacks, crates, tailings) is not
  used on the globe today. The log line says so: `[planet-looks] ochre junk: set dust_dunes`.

### Numbers recommended

None of the pacing numbers need to change. With the ship and carried tools the current data already
lands in the target: first tiles inside the first minute, base 2 by about minute 16, 15% at about
94 bot minutes. Income keeps up with prices: every card price was paid within a few minutes of
appearing (600 at 16 min, 2,400 at 25, 9,600 at 86, 38,000 at 90).

Not changed, and why:

- `ochre.look.junk.density`: no effect on pace (measured). It is a looks and frame-time choice only.
- `ochre.hub_defaults.clean_hexes` 6 (Verdance uses 4): with carried tools the six tiles cost 5 to 7
  minutes per base. Lowering it to 4 would help a player who arrives with weak tools. UNTESTED.

One thing to look at in the route (`data/ochre_route.json`): after base 3 wakes at minute 25 the
card reads "Clean 10% of Ochre" until minute 80. That is 55 minutes on one step with nothing new to
fly to. The tiles keep coming (4 to 8 a minute), so it is a guidance question, not a speed one.

### Rerun

```
tools/ochre_pace.sh                      # 45 game minutes, prints the table
tools/ochre_pace.sh 200 long --quit-at-pct=15   # until Ochre is 15% clean
OCHRE_PACE_CARRY="" tools/ochre_pace.sh 45 bare  # Lumi lands with bare tools
tools/ochre_pace.sh --read some.log      # the numbers of an older log
```

The script adds `--rocket` and `--carry-upgrades=...`. The second flag needs a five-line dev hook in
`systems/cradle_mode.gd` (shared file, patch in `/workspace/shared_patches/pace.patch`); without the
hook the flag is ignored and the run is the bare-tools row. The carried levels are an assumption
(Compartment 10, Scoop Speed 8, Scoop Width 8, Treads 8, Compactor 6, Baler, Lift II), set at the
top of the script: the bot bought almost nothing in its own Verdance run, so there was no measured
kit to copy. About one wall minute per five game minutes on a free machine.

Limits of these numbers: one run each, a bot and not a person, and the carried kit is a guess. The
Verdance reference bot stalled at "Repair the Wend Bridge" from minute 49, so its later minutes are
not a fair comparison.

### How thinner junk looks

`/mnt/project-files/ochre/pace_before.jpg` (density 1.25, as shipped) and `pace_after.jpg`
(density 0.8, tried locally only): the home base at landing, Low quality, 960x540. The landing
camera looks across the clean pad, so the junk is in the middle distance; the heaps and the litter
line on the horizon read the same in both. Since density does not change the pace, 1.25 stays.

## Bases and landmarks

Each of Ochre's eight bases is built from one of three prefabs (`data/planets.json` `ochre.hubs[]`,
`prefab` + `variant`), but each has its own landmark, ground and buildings so no two look alike from
the play camera or from the air. Code: `planet/planets/ochre/` (`sites.gd` builds a site,
`hubs.gd` the variants, `landmarks.gd` the big landmarks, `excavator.gd` the digger and its wheel,
`motion.gd` what moves).

| # | Base | Landmark (height) | Ground | Ruined (stage 1) | Woken (stage 2+) |
|---|---|---|---|---|---|
| 1 | Old Haul Depot (home) | Ore silo with conveyor gallery (19 m) | plated yard on sand | rust, gallery fallen, cap missing | patched and lit, gallery up |
| 2 | The Fallen Wheel | Bucket wheel, 20 m across | pale sand | wheel on its rim, a third under sand, leaning, buckets missing | wheel in a cradle of two A-frames, turning (about a minute a turn) |
| 3 | Spring Terraces | Glass spring dome (13 m) | salt pan, then crops | bare ribs, sand banked on the dome, dry pan | glass, pool, stone flume with running water from dome to pool (stage 3+) |
| 4 | Bench Cut | Wind pump on the top bench (top 33 m above the yard) | red pit gravel, three 4 m benches in banded rock | wheel missing blades, tail hanging, tower leaning, dry tank | wheel turns, tank full, rail on the top bench, crops along the benches |
| 5 | Mirror Field | Receiver tower (27 m) and about 50 sun mirrors, 4.6 x 3.2 m each | pale salt floor | sanded panes, drooped or off their posts, dark receiver | bright panes that turn with the brighter sun, warm receiver |
| 6 | Truck Stop OH-7 | Haul truck OH-7 (12 m) and the stop's sign (13 m) | oil-darkened sand | wheels in drifts, sign hanging by a corner | dug out, rig yellow, number plates, lit sign, fuel hose |
| 7 | Slag Dunes | Brick smelter stack (36 m) | dark clinker, slag tips up to 7 m | top third fallen and lying at the foot, loose bands | whole, a calm column of heat over the mouth (no smoke), slow red lamps |
| 8 | Sun-Glass Flats | Guyed survey mast (37 m) | sheets of fused green glass, glass pan | folded over at two thirds, guys slack | straight, cups turning, top lamp swelling and fading every 5 s |

Rules the builders keep:

- `OchreSites.build` sets meta `landmark` `{pos, top}` on the site node: `pos` is the wake console
  on walkable ground, `top` is where the beacon glows. `HubPurpose.landmark()` reads it.
- Hub 0 keeps |x|, |z| < 11 m clear for the start yard. Landmarks stand 20 m or more from the centre.
- Every base starts empty of machines. The kit buildings (office, shed, tanks) appear from stage 2
  and differ per base: see the `match variant` at the end of `OchreSites._hub_base`.
- Per-base ground is set in `OchreSites.ground_look` (uniforms of `ochre_terrain.gdshader`:
  `ground_tint`, `salt_floor`, `slag_amt`, `glass_amt`, `crop_amt`).
- Motion is one `OchreMotion` node per moving part (spinner, blinker, tracker) and is slow by
  design. Turning parts carry `no_collide`; their supports collide. Guy wires do not collide.
- The mirrors are one MultiMesh; the tracker re-aims them five times a second toward the
  brightest DirectionalLight3D in the scene, and lays them flat when no sun is up.
- The stack's heat is one camera-facing card (`ochre_heat.gdshader`, reads the screen texture),
  hidden past 260 m.

Looking at them without the game (about 5 s a still, through the render lock):

```
flock /tmp/gf-render.lock xvfb-run -a -s "-screen 0 960x540x24" godot --path . --rendering-driver opengl3 \
  --resolution 960x540 res://planet/planets/ochre/site_stage.tscn -- --no-intro --quality=0 \
  --ochre-board=/abs/out --ochre-hubs=0,1,2,3,4,5,6,7 --ochre-stages=1,5 "--ochre-cams=air:72,16,35;play:34,5,0"
```

It writes `h<hub>_s<stage>_<cam>.png` and prints draw calls, triangles and a census per base.
Draw calls measured this way, air camera, stage 5, before -> after this pass: depot 228 -> 228,
wheel 151 -> 156, terraces 130 -> 131, bench 229 -> 165, mirrors 204 -> 161, truck stop 121 -> 128,
slag 224 -> 229, glass flats 155 -> 142.

## Land between bases

Tag: `[ochre-land]`. Code: `planet/planets/ochre/ochre_hinter.gd` (class `OchreHinter`),
`ochre_hinter_props.gd` (the prop meshes), `ochre_haul_road.gdshader` (the road surface).

What is there, between the eight bases:

- **Haul roads.** Graded tracks link neighbouring bases (a spanning tree plus a few short
  cuts; about 22 km in all). Two tyre ruts, a ragged edge, a reflector post every 40 m, a
  culvert in the dips, a sign where a road meets a base's pad. Roads go round the lakes and
  avoid steep ground. No junk heap is laid on a road hex.
- **Camps.** Every few hundred metres along a road: two to four tin shacks, a shed, a water
  tank on a stand, an outhouse, a length of fence, a stack of stores.
- **Machines.** Half-buried dozer blades, ore carts on a scrap of rail, pipe stacks, giant
  tyres, drill rigs with their mast, and conveyor runs (several lengths in a line, some on
  trestles).
- **Power line.** Pylons march from Mirror Field and from Bench Cut to the home depot. About
  one in eight has fallen; its wires hang to the ground.
- **Survey marks.** Cairns, stakes with a ribbon, tripods, spread thinly everywhere.
- **Curiosities (rare).** A hard hat on a post, plastic flamingos, a row of boots, a bathtub.

Ruined and tidy: each thing has two looks. Ruined it leans, is sunk in a sand drift and is
rusty. Once its own hex is clean and at most one neighbour is still dirty, it stands straight,
the drift is gone and the paint is whole; a fallen pylon stands again and its wires are
strung. Roads lose their sand tongues the same way.

How it works:

- Everything is decided from the planet's seed, nothing is saved. The plan (roads by A* over
  the hex grid, then power line, stops along roads, scatter) is worked out on a thread at
  start (about 0.6 s of work) and never blocks a frame.
- Drawing streams near Lumi (820 m) inside a frame budget; each kind has its own view range,
  so the far land costs little from the air. Colliders exist only within 70 m.
- Solid things register in a keep-out (the land's own, since Ochre has no start-yard one):
  no junk inside or against them, and a soft lane along shack fronts.
- Nothing is placed on a base's pad (146 m at home, 88 m elsewhere), in water or on a shore,
  on a steep slope, on a road, or within 2.5 m of another solid thing.

Hook (shared files, handed over as a patch, not committed on this branch): `data/planets.json`
`ochre.hinter_script` names the script, and `planet/sites/orbit_sites.gd` builds it in place
of the Hinterland. `--no-hinterland` turns it off.

Numbers live at the top of the two scripts (`VIEW_M`, `ROAD_W`, `KINDS` …).

Dev flags (after `--`):

| Flag | What it does |
|---|---|
| `--ochre-land-report[=s]` | prints counts and timings after s seconds |
| `--ochre-land-goto=WHAT[,back,side,nth]` | puts Lumi by a camp, road, machine, drill, conveyor, curio, pylon or any prop kind |
| `--ochre-land-tour="spec;spec" --ochre-land-tour-out=PREFIX [--ochre-land-tour-wait=S]` | visits each stop, saves `PREFIX_n.png`, quits; a fifth number is an air camera height |
| `--ochre-land-tidy` | shows everything in its tidy look |
| `--ochre-land-hide` | plans but draws nothing (for "before" pictures) |
| `--ochre-land-sync` | plans on the main thread (timing) |
| `--ochre-land-walk` | runs `tools/ochre_hinter_walk.gd`: checks the whole plan and flood-fills on foot round six places; prints `[ochre-walk] PASS` or `FAIL` |

`tools/ochre_land_preview.tscn` shows the props in a line without the planet.

Planet 2, the desert strip-mine world. Each worker's piece has its own section here.

## Finish moment

When Ochre reaches 100% clean, a short film plays before the usual "Ochre is restored. System: N%." line and the letter: **the spring breaks through and runs across the pit**. 39 seconds, no words, no new characters, calm. Space or A pauses it, Esc or B skips it.

What the player sees:

| # | Shot (`id`) | Seconds | What happens |
|---|---|---|---|
| 1 | `dome` | 0 to 5.5 | Spring Terraces, the Spring Dome behind the dry pool bed. The bed darkens from the middle out and beads with water. Lumi and Juno stand by the wall, watching. |
| 2 | `well` | 5.5 to 11.5 | Low over the pool. Water wells up, fills it and leaves through the gap in the terrace walls. The gardens begin to green. |
| 3 | `rim` | 11.5 to 17 | From a bench just under the rim: the water comes over the edge, falls down the first wall and runs on along the bench. |
| 4 | `benches` | 17 to 22 | From across the pit: a thin bright stream down all nine benches. |
| 5 | `pond` | 22 to 27.5 | The pit floor. The stream comes down the last two steps into the old pond, which fills and clears, the two suns on it. |
| 6 | `green` | 27.5 to 33 | The wide bench. Green follows the water's edge, the wind pump begins to turn, the mirrors of Mirror Field catch the suns once, one after another. |
| 7 | `air` | 33 to 39 | Ochre's pit from the air: a blue thread from the spring on the rim to the pond. Fade to black, then the game's own report. |

### Where it lives

| File | What it is |
|---|---|
| `data/planets/ochre/finish_shots.json` | Every number: shots, cameras, what happens when (`tracks`), sounds, the set's layout and light. The `_doc` at its top explains each field. |
| `story/finish/ochre_finish.gd` | The film (`OchreFinish`). `OchreFinish.play(host, {"world": world}, done)` adds it under `host` and calls `done` when the game has the screen back. Built on `story/cine.gd` (black bars, pause, skip, hand-back of camera, HUD and controls). |
| `story/finish/ochre_finish_set.gd` | The set (`OchreFinishSet`): a pit of its own in its own 3D world, shown under the bars. Built from Ochre's kit: `OchrePit`, the planet's terrain material, the `oasis` prefab, Bench Cut's wind pump, Mirror Field's mirrors, the game's Lumi and Juno. |
| `story/finish/ochre_finish_*.gdshader` | The stream, its banks (damp, then green), the darkening pool bed, the mirrors' glint. |
| `tools/ochre_finish_preview.tscn` | Plays the film without the globe. |
| `tools/ochre_finish_stills.sh`, `tools/ochre_finish_render.sh`, `tools/ochre_finish_check.sh` | Pictures of single moments, the whole film as a contact sheet, and the "same world" check. |
| `tests/test_ochre_finish.gd` | The shot table is whole; a skipped film hands the screen back. |

The film is not in the game world. It writes nothing to the save and moves nothing in the world, so watching it, skipping it at any moment or closing the game in the middle leaves the same world. It is not stored as "seen": if the game is closed during the film, the report after it is still owed, so the film should play again on the next load (not tried).

### Changing it

- **Timing, cameras, what happens when:** edit `data/planets/ochre/finish_shots.json`. A camera position is `[x, y, z]` in metres from a named place: x is to the right when looking down the stream, y is up, z is back up the slope. How far the water has come (`tracks.front`) is in metres along the stream or a place name (`crest`, `bench_top+40`). The film prints the real lengths when it starts: `[ochre-finish] set built: stream 439 m (crest 43, bench 242-393, pond 431)`.
- **Sound:** `beds` are loops from the planets' own ambience (`wind_warm`, `water`), `sfx` are the game's sounds by name, `sting:first_sprout` is the music's own swell. No audio files were added.
- **Look of the set:** `place` (where the spring stands, the channel, the plants) and `light` (the suns, haze, exposure) in the same file.

### Seeing it

One picture at chosen seconds (about two minutes, through the render lock):

    tools/ochre_finish_stills.sh 4.5,9,15,20,26,31,37

The whole film as a contact sheet (one picture a second; 10 to 15 minutes on the shared box; `5` instead of `10` gives two a second on two sheets):

    tools/ochre_finish_render.sh screenshots/ochre_finish 10
    # writes screenshots/ochre_finish/frames/f_*.jpg and sheet_01.jpg

Headless, script errors only:

    godot --headless --path . --fixed-fps 10 res://tools/ochre_finish_preview.tscn -- --no-intro

In the real game (needs the hook in `systems/homeward_director.gd`, see below):

    godot --path . -- --fresh --planet-start=ochre --orbit-planet=ochre --orbit --no-intro --all-tech --planet-restore=3

`--all-tech` is needed on a fresh Ochre: without the later planets' tools the planet stops at 75% and `--planet-restore` does nothing.

Dev flags: `--ochre-finish-at=S` starts S seconds in, `--ochre-finish-skip-at=S` presses Esc at S, `--ochre-finish-pause-at=S` presses Space at S and again 30 frames later, `--ochre-finish-state` prints what the film could have disturbed before and after (`same world: true`), `--no-finish-film` (read by the hook) goes straight to the report. `--intro-frames=DIR --intro-every=K` saves the film as pictures, as for the opening film.

The check that the world is the same however the film ends:

    tools/ochre_finish_check.sh          # watched, skipped at the start, the middle, the last fade, paused then skipped
    tools/ochre_finish_check.sh --quick  # watched and skipped in the middle

Each case is the real game, headless. The game keeps running under the film and writes a few notes of its own in that time (time of day, the sky's turn), so the check first runs the same stretch with no film (`--ochre-finish-control`) and a film case may only show notes that run shows too.

### The hook in the game

`HomewardDirector._restored_beat` plays a planet's film when `story/finish/<planet id>_finish.gd` exists, then carries on with the report. Until the shared "one celebration film per planet" hook is merged this is a local patch (`/workspace/shared_patches/finish.patch`). Whatever the shared hook looks like, it only has to call `OchreFinish.play(host, {"world": world}, done)`.
