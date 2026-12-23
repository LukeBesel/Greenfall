# Everything beside the story: can it be earned, does it do what it says? 23 December 2026

Branch `team/side-content`, on `de6110de` (batch fifteen). Checked against the data, the live code, the finished five-planet save from the whole-game run, and runs of the real game without a graphics card. Nobody played this by hand.

## Corrected here

| What was wrong for the player | Now |
|---|---|
| **"Retire a robot to the nursery" could never be done on the round planet**, and it held the goal card for good: every goal after it stayed out of reach. Two achievements ("Happy Retirement", "Garden Party") were impossible for the same reason. | All three are hidden, like the other leftovers of the flat game (`later` in `data/homeward.json`). |
| The arctic fox, the turtle and the Cradle cranes lived on no planet. Without their photos the last Museum could never be full. Rime had no animals at all. | They live on Rime, on Tidewell's shore and over Stack Works (Verdance). |
| The curiosity achievements counted only the planet Lumi was on. The numbers in two texts were wrong too (29 for 36, six for seven). | They count what the Curiosities page counts. |
| "Take five flights between planets" counted only flights to the planet Lumi was on (4 after a full tour). | Counts the whole journey. |
| "Three different biomes" could never reach three. | "Land on three planets beyond Verdance." |
| "Unlock every song": the last song waited for a flag only a developer command sets. | It comes with the Homecoming. |
| The Lucky Clover hat had no source but one random crate. | A sure reward for 18 requests. |
| Swarm Sync: "Every one moves faster" left out six of eleven robot models. | All eleven, on one line. |
| Water Testing, Silt Filters and Clear Springs promise clearer lakes; on Verdance nothing changed. | Up to 36% of the murk in a dirty lake goes; the rest stays until the trash is out. |
| "Filter 1,000 m3 of air" and "Recycle 5 bales" didn't lead to the machine the player needs first. | They open its row at the workbench, or its study. |
| "Build a Skimmer for the lake" was still asked for with every lake clean. | Skipped at 100%. |
| Two achievements were both called "Naturalist"; three keepsakes spoke of "contracts". | "Well Read"; "requests". |

`docs/steam/achievements.csv` was written again from the data (it was 12 achievements behind). Nothing was sent to Steam.

## Fine as it is

- CDs: all 18 have a place, and a guarantee where they lie in rubble. Memory shards and keepsakes also surface when robots do the cleaning.
- Lumi's and Juno's looks, robot liveries and parts: every condition can be reached.
- Upgrades, Juno's five tracks, the trash bin and rocket levels: each number in the data is read by the live game, and the text fits.
- Requests: all eight kinds count on the round planet, also at 100%, since the wild ground between the bases still has trash.
- After 100% on Verdance: the Museum, the goals still open, the photos and curiosities, then the next planet.

## Decided (branch `team/side-choices`)

- The Robot Nursery, its goal and two achievements are out for launch: hidden, the code stays.
- One or two rats come out at night in clean towns, so their photo can't be missed for good. Seen in the real game.
- The CD "Sunbaked" says "Found on Verdance", and Verdance's Museum shows it.
- "Off-Road" (came together with "Two Suns, New Ground"), "Data Hoarder" (counted a currency that is gone) and "Home Improvements" (the story does it anyway) are retired. The game and the Steam list have 99; Steam gives a new game at most 100 ([Kotaku on the rule](https://kotaku.com/valve-adds-limits-to-steam-achievements-to-fight-rise-o-1826873740)). Whoever earned one keeps it in the save and it still counts for "Overachiever".
- Anvil has lizards and pigeons, which suit warm iron and factory roofs. Seen in the real game: 10 and 18. No other land animal fits, and nothing on Anvil asks for one.
- "Seed a new world" is hidden (`later.new_worlds` in `data/homeward.json`, dev flag `--new-worlds`). The Ark Bridge keeps the Heirlooms and any world seeded before.

## How it was checked

- Museums: `--fresh --orbit --no-intro --walk-museum --museum-guide --orbit-planet=<id>` on all five planets, then the same save with `--walk-museum=reload`.
- Animals: `--fauna-report=60` with `--orbit-planet=rime`; `--orbit-planet=tidewell --fauna-sea-shore`; `--orbit-spawn=-435,2640 --life-clean=14,4,-435,2620` on Verdance. Seen: 2 foxes, 6 turtles, 5 cranes.
- Goals after 100%: the finished save, each goal on the card marked done in turn, 16 deep.
- Tests: the whole set, 503 files: 4,748 pass, 1 failed. It expected the Recycler goal to open the Build list before its study is done, when the list has no such row; it now checks both cases, and passes with the other guide tests.

UNTESTED: how the clearer lakes and the new animals look on a screen; earning all of it in one save by play.

## Is "Seed a new world" good enough to bring back? No (23 December 2026)

Played on a copy of the finished save (`--new-worlds`, then `--new-world=5` and `--full-run`), about 10 game minutes. The test player then
stopped because no Bot Bay was built there, which is a limit of that player, so everything after minute 10 is UNTESTED.

- It starts without errors, but it is Verdance again: the same start town, the same Bellford, the same treasure places. The world's seed is
  not used for the round planet (`scenes/slice_orbit.gd`, `globe.mix`). Only the name, the colours and two modifiers differ.
- The first goals and WREN's memories are Verdance's too, for a player who has just finished them.
- Some modifiers change things the round planet no longer has, such as supply drops.

Keep it hidden for launch. To bring it back it needs its own ground and towns from the seed, no repeated story, and only modifiers that do something.
