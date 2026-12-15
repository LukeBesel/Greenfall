# Parts found in the junk (no digging): rates, pacing and what to change

Fable thread "Work Fable queue from F031", 15 Dec 2026. Follow-on from F120.
Base: `codex/planet-one` 2c7a32ed. Branch: `fable/verdance-parts-in-junk-2c7a32ed`.
New files only. Nothing here is wired into the game; Codex integrates.

## Lucas's rule (15 Dec 2026)

- "Digging should not be part of the game."
- "Parts are just found within the junk, but only you and the specific robot whose job it is
  to find them. Not other bots."

## Lucas's decision on the finder (15 Dec 2026, 22:59Z)

"only find parts." The finder robot does not clean. This is what the model already assumes, so
the tables below stand as they are.

## Proposed rates

| Who | Rate | In play |
|---|---|---|
| Lumi's scoop | 0.30 Parts for a standard 1.22-unit bite of mixed junk, paid 1 Part at a time | about 1 Part every 3 or 4 bites |
| Finder robot | 0.10 Parts for the same amount of junk it sifts | about 1.8 Parts a minute at Mk I |
| Every other robot, hauler and base keeper | 0 | never |

- Finder robot price in the model: 150 cubes and **0 Parts** (then x1.35 like every robot). It
  must cost no Parts, or a player with none could not buy the thing that finds them.
- One finder, at Landing Yard, bought with the first Haul Bug (about minute 34). More finders
  only add surplus (measured below).
- Suggested split by junk kind for Lumi, Parts per unit of junk (the finder gets a third):
  electronics 0.60, metal 0.40, plastic 0.20, glass 0.20, rubber 0.10, paper 0.10. Their mean over
  `data/junk.json`'s mix is 0.2466 a unit = 0.30 a bite. Only the mean is tuned; the split keeps
  today's order (metal pays most in `data/hub.json` "materials", electronics drop the parts).
- Pay small and often. The same average paid the way today's scoop drops pay (rarely, 5 to 200
  Parts) made the slowest of 40 players wait until minute 43.4 for the first Haul Bug instead of
  34.4, and reach 15% 3.5 minutes later.

## Time to each Parts price

Pace model (`tools/verdance_pace.py`, unchanged, used as a library), 40 seeds, median active
minutes, direct player. "Wallet" is the Parts held just after paying.

| Checkpoint (Parts price) | Today | Proposed | Wallet today | Wallet proposed |
|---|---|---|---|---|
| First Scoopie (30) | 23.1 | 23.1 | 10 | 10 |
| Haul Bug 1 (40) | 33.1 | 32.4 | 1 | 1 |
| Workshop, Base level 2 (80) | 48.6 | 50.6 | 44 | 111 |
| Bridge (25) | 52.1 | 54.1 | 39 | 114 |
| Garden Row woken | 94.1 | 93.8 | | |
| First rocket (one seed) | 94.8 | 94.6 | 487 | 577 |
| Gantry Works woken | 113.3 | 113.1 | | |
| Research Desk | 114.8 | 114.6 | 712 | 698 |
| Bot Fabricator (200), "one arm" player, one seed | 114.8 | 115.1 | 634 | 613 |
| Signal Heights woken | 142.1 | 141.8 | | |
| Base level 4 (one seed) | 155.6 | 155.3 | 1,330 | 802 |
| Mk II cleaners (200) | 195.6 | 195.3 | 3,784 | 1,760 |
| 15% gate | 216.8 | 216.6 | | |
| Orbital drive | 217.3 | 217.1 | 5,680 | 2,446 |

The Workshop and bridge come 2.0 minutes later because the finder's 150 cubes are spent at minute
34; without buying a finder they land at 48.1.

Five kinds of player, minutes to 15% / minutes spent waiting on Parts alone / Parts left over:

| Player | Today | Proposed |
|---|---|---|
| Direct (scoops 65% of the time) | 217 / 3 / 5,680 | 217 / 2 / 2,447 |
| One Fabricator arm | 197 / 3 / 4,928 | 197 / 2 / 880 |
| Bridge first | 220 / 3 / 5,602 | 220 / 2 / 2,373 |
| Light scooper (35%) | 245 / 14 / 5,758 | 247 / 9 / 1,504 |
| Robot watcher (15%) | 306 / 53 / 7,297 | 303 / 60 / 900 |

Where the Parts come from in the proposed direct run: Lumi 3,670, the finder 351. Today's income
taken out: 5,375 (flat scoop salvage, scoop part drops, and 1 Part for every cell any robot or
keeper cleans). Parts spent are the same 2,683.

What the search showed (`--tune`, 5 players, 12 seeds, 72 rules; plus a 4-seed sweep of lower
rates while exploring):

- Lumi at 0.20 a bite with no finder: Parts waits of 23 minutes for the direct player and 116
  for the light scooper (4-seed sweep).
- Lumi 0.30 with no finder already matches today for players who scoop. The finder is what keeps
  a player who mostly watches robots moving: at 0.10 the robot watcher reaches 15% at 303 minutes
  (306 today); at 0.20 at 290, which is faster than today.
- A finder at every yard leaves 700 to 1,300 more Parts unspent and no gate moves earlier, since
  the Parts waits fall before the second yard exists.

## What the model does and does not show

- The first 23 minutes (to the first hire) are the pace model's measured opening and are not
  re-rolled. Lumi's average there is close under both rules (about 0.22 Parts a unit today from
  flat salvage plus drops, 0.25 proposed).
- The finder sifts at a Scoopie's rate and stops when its yard is clean. It adds nothing to the
  cleaned share in the model. Lucas has decided it only finds Parts, so this matches.
- Goal rewards, wake gifts and opening Parts are kept as they are.
- This is a model run, not a played game. Not run: full suite, `tools/check_exit.sh`, live game.

## Commands

```
python3 tools/fable/parts_in_junk/model.py              # today against the proposed rates, 5 players
python3 tools/fable/parts_in_junk/model.py --seeds 200
python3 tools/fable/parts_in_junk/model.py --tune       # the search behind the rates (about 1 min)
python3 tools/fable/parts_in_junk/model.py --lumpy      # small steady finds against rare large ones
godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_parts_in_junk.gd -gexit
```

Test result: 5 of 5 pass, 221 asserts (mix mean within 1% of 0.30 and 0.10 a bite; other robots
find 0 in 20,000 rolls; measured rates within 3% over 200,000 units; same seed gives the same
finds; the first robot's 30 Parts take 65 to 152 bites over 200 players; a large piece pays its
share).

## Files

- `systems/fable/parts_in_junk/junk_parts.gd`: `expected(who, type_id, vol)`,
  `roll(who, type_id, vol, rng)` returning whole Parts, `mean_per_unit(who, junk_types)`.
  No state, no saves, no autoloads; preload it by path.
- `tests/test_fable_parts_in_junk.gd`
- `tools/fable/parts_in_junk/model.py`: `Rule`, `JunkRun(vp.Run)`, `CHOSEN`.

## What Codex would change (nothing below is done)

Add:
1. Lumi's scoop: in `player/patch.gd` where a piece lands (line 1178), replace
   `_maybe_salvage_part(type_id)` and `_salvage_materials(type_id, vol)` with one
   `JunkParts.roll(JunkParts.Who.LUMI, type_id, vol, rng)` and pay it with the existing
   `FeelFx.parts_paid`. Whole Parts only, so the wallet stays in whole numbers.
2. A finder robot kind in `data/robots.json` (cubes only, no Parts price) that rolls
   `Who.FINDER` on what it sifts. Name, look and where it is sold are Codex's and Lucas's call.

Remove or change:
1. Flat scoop salvage: `scenes/slice.gd` `salvage_materials` (the `data/hub.json` "materials"
   Parts rates for metal, plastic and glass). The composter call in it stays.
2. Scoop part drops: `data/robots.json` "part_drop" and `Patch._maybe_salvage_part`. The rarity
   items (`data/parts.json` "rarities", `RobotParts.salvage`) then have no source except saves
   that already hold them.
3. Cell salvage for robots: `systems/hex_salvage.gd` pays 1 Part (+0.5 per woken base) for every
   first-time clean "by Lumi or a robot". This is the largest income today and breaks the rule.
   Remove it, or the finder is pointless.
4. Buried parts: `HexField.bury_parts`, `SphereField._roll_parts`, `player/detector.gd`, the
   "dig" prompt, `data/parts.json` "detector", and `RobotBuilder._on_part_found`
   ("dig_fragment_chance": Settler Fragments tucked inside dug parts need a new home or go).
   Saves hold buried part state; loading must ignore it.
5. Detector Coil (`data/upgrades.json` "detector_range") and Signal Finder ("signal_finder"),
   their entries in `data/workbench.json` "upgrade_order", and `Pace.signal_finder()` /
   the `has_signal_finder` flag. Players who bought them need a refund or a replacement.
6. The Rare Part Signal event (`data/events.json` "rare_part_signal", its code in
   `systems/events.gd`). F119's settle fix is then not needed.
7. Guidance text and hints that teach digging: `story/objectives.gd` ("Follow the signal and
   press ... to dig.", "Dig up parts, or find them in trash.", the part detector section near
   line 3062), `systems/cradle_mode.gd` "signal_explained", the detector readout in `ui/hud.gd`
   (near line 602).
8. Tools and tests that dig: `tools/autoplay.gd`, `tools/walk_*.gd`, `tools/events_check.gd`,
   `tests/test_events.gd`, `tests/test_event_save.gd`, `tests/test_pace.gd`.
9. `tools/verdance_pace.py`: its `advance_work` credits the three old incomes; move the rule in
   so the shipped pace checks measure the new one.
10. The "detector" sound is also used by `planet/cd_finds.gd` and `story/first_seed.gd`; keep it.

## Open for Lucas

- One finder, or one allowed at every base? Modelled: one at home; more change nothing but the
  surplus.
- What happens to the rarity names (Rusty to Legendary Settler-Made) once parts are plain
  Parts counts?

## Handoff

All work is on this branch in one commit. No existing file is edited. To resume: run the
commands above; change `CHOSEN` in `model.py` and the three constants at the top of
`junk_parts.gd` together (the test ties the kind table to the per-bite mean).
