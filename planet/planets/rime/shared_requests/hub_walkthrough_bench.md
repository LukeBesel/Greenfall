# `--hub-walkthrough` fails on every planet at its last check (not a Rime fault)

Shared file: `planet/sites/hub_walk.gd` (`_visit`, the block "The bench, the beacon, the HUD").

What was run (23 Dec, branch team/rime-bases merged up to team/lead with PR 171), two hubs each:

- Rime: `godot --headless --path . -- --fresh --orbit-planet=rime --no-intro --hop-skip --hub-walkthrough --hub-walk-hubs=2`
  thaw_springs and derrick_nine: every step passes (town, landmark kind, reach, asleep, prompt, wake,
  gift, HUD "BASES 3/7"), then `bench: no field bench; beacon: not lit`.
- Verdance, same flags with `--orbit`: garden_row and gantry_works also FAIL, with
  `bench: 16 m from the pad; beacon: not lit`.

Why:

- `beacon: not lit` is the walkthrough's own expectation on every planet. `HubPurpose._refresh()` only
  shows the woken landmark's beacon while no card beam draws ("one guide at a time"), and right after a
  wake the card points at the next base, so `_beacon.visible` is false at the moment the walk looks.
- `bench: ...` assumes the wake chain built a field bench. Verdance's chains name
  `{"do": "build", "id": "bench"}`, which `_fill_chain` builds (and it now stands 16 m from the pad, over the
  check's 14 m). Rime's hubs have no chain of their own (`hub_defaults` is `clean_hexes` only), so nothing
  builds a bench: that is the "every base starts empty, the player builds every machine" rule, not a
  missing machine. Rime's yards do offer the bench spot (`anchors()`; tests/test_rime_bases.gd checks a
  robot reaches it from the bot bay at nine bases).

Asked of the owner of hub_walk.gd: check the bench only when the hub's chain has a `build bench` step,
widen or drop the 14 m limit, and either wait for the card beam to clear before reading `_beacon` or
check the beacon node exists with the landmark's `top`. No Rime file needs to change for this.
