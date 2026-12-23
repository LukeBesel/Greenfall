# Ochre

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
