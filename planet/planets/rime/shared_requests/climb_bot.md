# The autoplay bot on Rime's long card (tools/autoplay.gd)

`climb_bot.patch`, written against **team/tidewell** (it changes that branch's `_do_find`). Test player
only: nothing in the shipped game changes.

1. **A find under the trash is walked to first.** `_do_find` made the find's hex the focus from any
   distance. Trash only loads near Lumi, so from far off the cell looked empty, the bot skipped it, took
   it up again on the next tick and cleaned nothing else. On Rime this stopped the bot twice: 25 minutes
   at Thaw Springs with 0 of 6 hexes (the mitten lies 200 m from the pad), and 25+ minutes on "Find a
   keepsake" at Drill Camp (the thermos lies 270 m out). With the patch it cleans at Thaw Springs at once.
   A person was never stuck: the beam stands on the find.
2. **It builds the machine a `type: build` step names** (Rime's Telescope) through `HubBuilds`.
3. **It claims finished requests** while the card asks for them (`contracts_done`).

Apply: `git apply planet/planets/rime/shared_requests/climb_bot.patch`
