# The autoplay bot on Rime's long card (tools/autoplay.gd)

`climb_bot.patch`, written against team/lead (c93c7528). Test player
only: nothing in the shipped game changes.

1. **A find under the trash is walked to, cleared and only then left.** `_do_find` made the find's hex
   the focus from any distance. Trash only loads near Lumi, so from far off the cell looked empty and
   the bot skipped it, took it up again on the next tick and cleaned nothing else. Then, once there, it
   left for the bench 270 m away after every bale. On Rime that cost 25 minutes at Thaw Springs with
   0 of 6 hexes (the mitten lies 200 m from the pad) and over two hours on "Find a keepsake" at Drill
   Camp (the thermos lies about 270 m out). With the patch the keepsake takes 6 minutes. If a straight
   line does not get it there in a minute (the yard's walls), it is set down beside the hex and says so
   in the log (`[bot-find]`). This was the bot's fault alone: the hex is ordinary ground with 200 light
   pieces, and the card's beam stands on it.
2. **It builds the machine a `type: build` step names** (Rime's Telescope) through `HubBuilds`.
3. **It claims finished requests** while the card asks for them (`contracts_done`).

Apply: `git apply planet/planets/rime/shared_requests/climb_bot.patch`

4. **It feeds the Recycler** while the card counts recycled bales, Haul Bugs or not. Without it "Recycle
   20 bales" (12 now) stood for 55 minutes. After 8 s of walking against a wall it is set on the plate.
5. **Keepsakes at other bases** ("Find all three of Tomas's things"): the bot has no trip back to an awake
   base, so it waits four minutes for each and takes it (logged as a stand-in). A person flies there.
6. **It waits for a base's yard to stand** before it looks for the marked build spot. In the last pacing
   run the spot was not there yet, the bot took that for "earn the price", and walked off towards home for
   25 minutes. This one line was added after the last run: UNTESTED.

Still slow in the bot, not patched: it only flies when it happens to stand within 7.5 m of its bench, so
"Fly to the next base" can take 5 to 20 minutes with the price in hand. A person walks to the rocket.
