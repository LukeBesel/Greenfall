# The autoplay bot on Rime's long card (tools/autoplay.gd)

`climb_bot.patch`, written against team/lead at 5e6aaa62. Test player only: nothing in the shipped game
changes. Apply: `git apply planet/planets/rime/shared_requests/climb_bot.patch`

1. **It builds the machine a `type: build` step names** (Rime's Telescope) through `HubBuilds`.
2. **It claims finished requests** while the card asks for them (`contracts_done`).
3. **It feeds the Recycler** while the card counts recycled bales, Haul Bugs or not. Without it the recycle
   step stood for 55 minutes. After 8 s of walking against a wall it is set on the plate, and says so in
   the log (`[bot-find]`).
4. **It waits for a base's yard to stand** before it looks for any marked build spot, not only the bin.
5. **It flies once the price has been in hand for a minute.** Before, it flew only when it happened to stand
   near its bench: "Fly to the next base" took 5 to 20 minutes, once more than 80.

An older version also walked to finds. team/lead does that itself now, so that part is gone. The request for
a beam on tower, bench, machine and request steps is gone too: team/lead has it.
