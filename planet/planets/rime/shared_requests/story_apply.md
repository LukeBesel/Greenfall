# Rime story: small changes wanted in shared files

Rime's card, chapters, base lines and WREN lines now live in `data/planets/rime/` and the game reads
them there. These shared changes would finish the job:

1. **Old Rime saves land on the wrong step.** The card grew from 8 to 26-28 steps, so a saved step
   number points at a different step. In `story/objectives.gd` `_ready`, beside the `local_route_v2`
   reset, add the same for Rime under a new flag (`local_route_v3`: set it, `step = 0`, `_catch_up`
   finds the first unmet step without paying rewards again). `tests/test_away_objectives.gd`
   `test_a_save_from_before_the_tower_step_lands_on_the_right_step` then expects `rime_ice` for Rime
   with the tower built (it fails today with this branch: 11 of 12 pass).
2. `rime_plow` works through the generic robot path with `needs_bench: 2`. The Dredger has a nicer one
   (the card turns into "Build the Bot Bay", bench row preselected). Adding `rime_plow` beside
   `tw_dredger` in `story/objectives.gd` (row `build_frost_plow`) would give the Frost Plow the same.
3. `data/story_reasons.json` has no `goal_reasons.by_planet.rime`, so every "Wake base k of 7" step
   shows the shared line. Per-base wake lines could go there (`hub_wake_2` ... `hub_wake_7`), or in a
   per-planet file if the interface gains one.
4. A WREN line contradicts Rime's story: "The miners melted this moon's lakes for coolant and shipped
   the water off-world." (data/wren_lines.json, heard about 0.7 min after landing). The story says they
   sold the heat and the lakes froze.
5. The Rime command view says "VERDANCE · GOAL 15% CLEAN".
