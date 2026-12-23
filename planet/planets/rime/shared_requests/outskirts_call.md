# outskirts_call.patch: call a planet's outskirts hook when the globe is ready

File: `planet/sites/orbit_sites.gd` (shared; NOT committed on team/rime-outskirts, only tested locally).

What it does:
- `_ready` calls a new `_build_planet_outskirts()` right after `_build_hinterland()`.
- It loads `res://planet/planets/<planet id>/hooks.gd` if that file exists and calls
  `outskirts(so.w, ctx)` with ctx = planet, grid, terrain, cells, hubs (unit directions of
  `sm.sites`), seed (the globe's `seed_value`), keep_out (`globe.yard_keep_out()`), focus (Lumi).
  Skipped when the planet has a hinterland (Verdance) or with `--no-outskirts`.
- If the returned node has them, it is wired the way the hinterland is: signal
  `keep_out_late(cells)` -> `_sweep_late_keep_out`, `is_track_cell` -> `SphereField.pile_block`,
  `ensure_decided` -> `SphereField.before_lay`.
- Dev: `--outskirts-report=S` prints the node's `stats` and `debug_nearest` (spots as
  `--orbit-spawn=x,z`) after S seconds.

Why: without it `planet/planets/rime/rime_outskirts.gd` is never built in the game (the hook in
`planet/planets/rime/hooks.gd` has no caller yet). All game checks of the Rime outskirts were run
against exactly this patch.

Notes for the owner of the shared file:
- `before_lay` makes the node plan its whole pipeline in one go during the load (about 140 ms on
  the helper box, once). Without `before_lay` it plans over a few frames instead.
- The node needs `focus` in the tree before it draws anything; it streams round `focus`.
