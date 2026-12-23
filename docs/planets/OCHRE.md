# Ochre

## Pace

Measured 23 December 2026 on build `76c06353`, headless, the autoplay bot (`tools/autoplay.gd`), game
minutes at `--time-scale=8`. One run per row unless it says otherwise. Rerun with
`tools/ochre_pace.sh` (below).

### What was asked

A 45 minute `--autoplay` run on Ochre was reported at 27 tiles and 17,300 Glass, against 901 on
Rime and 1,951 on Anvil, and the cause was thought to be junk density. Ochre needs about 830 tiles
for the 15% that opens the next planet (829 counted in the run that got there).

### What the runs showed

The slow number came from how the test lands on Ochre, not from Ochre's junk.

| Run (45 game minutes unless noted) | Tiles | Glass earned | First tile | Base 2 awake | Base 3 awake |
|---|---:|---:|---:|---:|---:|
| Verdance from a cold start, same bot (reference) | 45 | about 27,000 | 6.0 min | not in 135 min | no |
| Ochre, test landing as it was (no ship, bare tools), density 1.25 | 55 | 38,300 | 2.0 min | never | never |
| Ochre, with the ship (`--rocket`), bare tools, density 1.25 | 82 | 37,300 | 2.0 min | 37.9 min | no |
| Ochre, with the ship, bare tools, density 0.8 | 82 | 39,300 | 2.0 min | 37.9 min | no |
| Ochre, with the ship and Lumi's tools from Verdance, density 1.25 | 234 | 91,400 in hand (earned not logged at 45) | 0.7 min | 16.4 min | 24.9 min |

The last row carried on until Ochre was 15% clean: **93.9 game minutes, 829 tiles, 1,042,000 Glass
earned, 5 bases awake, 27 robots, no robot stuck.** Tiles along the way: 6 at 5 min, 16 at 10,
49 at 20, 113 at 30, 234 at 45, 354 at 60, 746 at 90. The bot never gets lost and never stops to
look around, so a person is slower: about 2.5 hours is a fair reading of this run.

Three things made the first measurement slow:

1. **No ship.** `--planet-start=ochre` gives the arrival kit but not the rocket Lumi arrived in
   (`OrbitSites.rocket_unlocked()` is false, a real arrival sets `GameState.orbit.rocket_owned`).
   The card says "Fly to the next base" from minute 5 and the bot can never do it, so only the home
   base's three Scoopies and Lumi clean for the whole run. On Ochre almost all cleaning past the
   first half hour comes from woken bases (each cleans its own region while Lumi is away,
   `planet/sites/base_keepers.gd`) and from the bigger crews that higher base levels allow.
2. **Bare tools.** Lumi's own upgrades travel between planets (`data/upgrades.json` `travels`,
   `CradleMode.restore_locker`), but the test landing starts with none: a 12-unit chest and the
   slowest scoop. Bare-handed, the six tiles a far base asks for take Lumi about 22 minutes; with
   tools from Verdance they take 5 to 7.
3. **Junk density does nothing to the pace.** `planet/orbit/sphere_field.gd` lays
   `DRAW_PIECES x density` pieces on a tile, then scales their volumes so every tile holds the same
   407 units (`FLAT_HEX_VOL`). More pieces are each lighter. Robots work in units, woken bases in
   whole tiles. Changing density from 1.25 to 0.8 changed nothing that the run-to-run noise does
   not also change (82 tiles both times, Glass within 5%).

Two data facts found on the way (both in shared files, neither changes the pace):

- The density the game uses is **1.25** (`data/planets.json` `ochre.look.junk.density`). The 1.6 in
  `data/planet_looks.json` is overridden by it, and `ochre.pieces_mult` 1.6 is not read on the globe.
- The same `look.junk` block sets `biome` to `dust_dunes`, so the globe draws the shared Dust Dunes
  junk set. `planet/planets/ochre/junk_biome.json` (drill bits, ore sacks, crates, tailings) is not
  used on the globe today. The log line says so: `[planet-looks] ochre junk: set dust_dunes`.

### Numbers recommended

None of the pacing numbers need to change. With the ship and carried tools the current data already
lands in the target: first tiles inside the first minute, base 2 by about minute 16, 15% at about
94 bot minutes. Income keeps up with prices: every card price was paid within a few minutes of
appearing (600 at 16 min, 2,400 at 25, 9,600 at 86, 38,000 at 90).

Not changed, and why:

- `ochre.look.junk.density`: no effect on pace (measured). It is a looks and frame-time choice only.
- `ochre.hub_defaults.clean_hexes` 6 (Verdance uses 4): with carried tools the six tiles cost 5 to 7
  minutes per base. Lowering it to 4 would help a player who arrives with weak tools. UNTESTED.

One thing to look at in the route (`data/ochre_route.json`): after base 3 wakes at minute 25 the
card reads "Clean 10% of Ochre" until minute 80. That is 55 minutes on one step with nothing new to
fly to. The tiles keep coming (4 to 8 a minute), so it is a guidance question, not a speed one.

### Rerun

```
tools/ochre_pace.sh                      # 45 game minutes, prints the table
tools/ochre_pace.sh 200 long --quit-at-pct=15   # until Ochre is 15% clean
OCHRE_PACE_CARRY="" tools/ochre_pace.sh 45 bare  # Lumi lands with bare tools
tools/ochre_pace.sh --read some.log      # the numbers of an older log
```

The script adds `--rocket` and `--carry-upgrades=...`. The second flag needs a five-line dev hook in
`systems/cradle_mode.gd` (shared file, patch in `/workspace/shared_patches/pace.patch`); without the
hook the flag is ignored and the run is the bare-tools row. The carried levels are an assumption
(Compartment 10, Scoop Speed 8, Scoop Width 8, Treads 8, Compactor 6, Baler, Lift II), set at the
top of the script: the bot bought almost nothing in its own Verdance run, so there was no measured
kit to copy. About one wall minute per five game minutes on a free machine.

Limits of these numbers: one run each, a bot and not a person, and the carried kit is a guess. The
Verdance reference bot stalled at "Repair the Wend Bridge" from minute 49, so its later minutes are
not a fair comparison.

### How thinner junk looks

`/mnt/project-files/ochre/pace_before.jpg` (density 1.25, as shipped) and `pace_after.jpg`
(density 0.8, tried locally only): the home base at landing, Low quality, 960x540. The landing
camera looks across the clean pad, so the junk is in the middle distance; the heaps and the litter
line on the horizon read the same in both. Since density does not change the pace, 1.25 stays.
