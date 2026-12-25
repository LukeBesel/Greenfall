Requested by Lucas

# Twelve achievements for Ochre, Tidewell, Rime and Anvil, and counts that are right on every planet

Not READY yet: the tests are asked for and have given no result.

## What is new

Of the 116 achievements none named a planet after Verdance. Now each of the four has three, for the ends of its long chapters:

| Planet | Name | For |
| --- | --- | --- |
| Ochre | Leave the Lights On | Switch on Sam's lamp line |
| Ochre | Load 42 | Bring OH-7 his last load, a whole garden |
| Ochre | Where Sam Stood | Find all six places where Sam took his pictures |
| Tidewell | Safe Journey | Bring the whale to deep water |
| Tidewell | Everyone Got Home | Hang the Marigold's bell at the Old Ferry Dock |
| Tidewell | After the Storm | Sit out the storm and hang up Ruth's lantern |
| Rime | A Seat at the Table | Build the midwinter hall and sit down at the long table |
| Rime | What the Lake Says | Skate the old lines, then listen to the lake |
| Rime | Warm Windows | Wake every base (16) |
| Anvil | The Ninth Engine | Drive the garden train and read the driver's book |
| Anvil | The Way Home | Cast the five rings and light the home light |
| Anvil | The Whole Works | Wake every base (20) |

- They tell what happens on a planet, so the Codex lists them from the first landing on it.
- They pay nothing. Prices, route and pace are as they were.
- An old save earns the ones whose deed is in it, the next time that planet is played. Chapters that an older save has passed by on Tidewell are filled in as done, so that the card goes on. That does not earn anything: the chapter's own notebook must be in the save too.

## What was counted wrong

- **Naturalist** (10 animals) and **Wildlife Photographer** (6 animals) counted only the animals of the planet Lumi stood on. The Codex pages and the pictures come along to every planet, so these are counted now.
- **First Meadow**, **Verdance Bloom** and **Evergreen** say "Verdance", and came for the land of any planet. They count on Verdance only now. Who has them keeps them.
- Looked at and right: curiosities, wild curiosities, landmarks, robots, CDs, relics, shards, planets reached, flights.

## Steam

- Steam allows a new game 100 achievements, and all 100 are taken. The twelve carry `"steam": false`, are never sent, and the list for Steamworks (`docs/steam/achievements.csv`) is unchanged.
- **Repaired on the way:** Steam answers "no" to a name it does not know, the same "no" as before the player's data has arrived. The game then asked and stored again every 30 seconds for as long as it ran. That would have happened with every name not yet entered in Steamworks. Now a "no" is final once Steam has taken one name.

## Files

- `data/achievements.json`, `systems/achievements.gd`, `steam/steam_service.gd`
- `tools/steam/export_steam_csv.py`, `tools/steam/capsules.gd`, `docs/steam/README.md`: the lists and icons for Steam leave the twelve out
- `tools/words/new/playtest-achievements.json`: 24 texts in six languages
- New: `tests/test_planet_achievements.gd`
- `tests/test_achievements.gd`, `tests/test_extras.gd`, `tests/test_side_content.gd`, `tests/test_races.gd` (belongs to the races): they count the list, and now know the twelve

## How it was tested

Tests asked for, no result yet: test_planet_achievements, test_achievements, test_steam, test_side_content, test_extras, test_races, test_one_planet, test_goal_audit, test_bloom, test_trail_cat, test_find_everything, test_profile_rewards, test_bughunt_systems, test_planting_gone.

`test_planet_achievements` checks: each of the twelve can be earned alone and lasts through a save; the keys and numbers are the ones the chapters write; a chapter that was passed by earns nothing; an old save earns only what it did; bases count on their own planet; pictures exist; all texts in six languages, in characters the fonts have; Steam gets exactly its list, and an unknown name is let go.

## UNTESTED

- Earning one by playing its chapter to the end.
- The look of the Codex page with the new cards.
- The real Steam. Only a stand-in was asked.
- The translations were written with the names used so far and read by no native speaker.
- `export_steam_csv.py` was changed and not run (no Python here). The test compares its rule with the list.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
