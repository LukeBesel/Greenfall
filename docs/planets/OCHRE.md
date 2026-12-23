# Ochre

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
