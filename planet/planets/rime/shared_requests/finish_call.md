# Shared request: call a planet's own finish moment at 100% (finish_call.patch)

File: `systems/homeward_director.gd` (shared, not committed on this branch). Apply with
`git apply planet/planets/rime/shared_requests/finish_call.patch`.

What it does:
- `_planet_moment(k)`: loads `res://planet/planets/<id>/hooks.gd` if there is one, calls
  `finish(world, {planet, index, lumi, site})` (site = the SiteManager root of the nearest base, or
  null), and waits for the returned node's `finished`, at most 60 s. A planet without hooks, or
  whose hook returns null, goes straight on.
- `_restored_beat(k)` waits for it before the fanfare, the "is restored" toast and the letter
  (planets 2-5 only; Verdance's renewal title is untouched). `_restored_beat` becomes a coroutine;
  `_pump` does not wait for it, and the film keeps `_quiet()` false while it runs (story/cine.gd
  is in StoryScene.FILMS), so nothing else is pumped over it.
- Dev: `--planet-finish=S` plays the current planet's moment S seconds in, without touching the
  save (prints `[home] planet moment over`). `--planet-restore` did not reach 100% on a fresh
  Rime (Homeward.cap_for caps it), so this is the way to see the moment in the game.

Why: Rime's moment (planet/planets/rime/rime_finish.gd, the ice opens and the aurora wakes) is
built and plays from hooks.gd, but nothing in the shared code calls `finish` yet.

Checked with this patch applied locally: headless
`godot --headless --path . -- --fresh --orbit --planet-start=rime --no-intro --planet-finish=25 --quit-after=110`
prints `[rime-finish] begins`, `played at 34.0 s`, `finished`, `[home] planet moment over`, no
script errors. NOT checked: the real 100% path through `_on_restored` (needs a save at 100%).

Also wanted from the shared side, not in the patch:
- The opened water and the stronger aurora last until the world is left. To keep them after a
  load, the shared code would call `RimeFinish.play`-like `restore` when a restored Rime loads
  (`Homeward.beat_done("rime_restored")`); say so and I add the function.
- The moment's text (two WREN lines, `LINES` in rime_finish.gd, between the l10n markers) needs
  adding to locale/ by whoever owns it.
