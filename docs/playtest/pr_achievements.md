Requested by Lucas

# Twelve achievements for Ochre, Tidewell, Rime and Anvil, and counts that are right on every planet

Not READY yet: the tests run again on the repaired version, no result yet. Reviewed by a second helper: see "The review".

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
- They pay no Cubes and no Parts. Like every other achievement each gives Lumi 15 points towards the next level. Prices and route are as they were.
- An old save earns the ones whose deed is in it, the next time that planet is played. Chapters that an older save has passed by on Tidewell are filled in as done, so that the card goes on. That does not earn anything: the chapter's own notebook must be in the save too. On such a save these three stay open in the Codex and cannot be earned there.
- Their counts are known on their own planet only. Elsewhere the card stands in the Codex without a number.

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
- `ui/codex_screen.gd` (one line): no "0 / 16" on a planet's own card while Lumi is elsewhere
- `docs/RACES.md` (one line): the 100 are Steam's list, the game shows more
- New: `tests/test_planet_achievements.gd`
- `tests/test_achievements.gd`, `tests/test_extras.gd`, `tests/test_side_content.gd`, `tests/test_races.gd` (belongs to the races): they count the list, and now know the twelve

## How it was tested

Before the review: 154 tests, 153 passed (together with two other branches). The one that failed found a picture that does not exist ("heart", on Everyone Got Home). It has the tick now, as in the list of names in that chapter.

Asked for again after the repair, no result yet: test_planet_achievements, test_achievements, test_steam, test_side_content, test_extras, test_races, test_one_planet, test_goal_audit, test_bloom, test_trail_cat, test_find_everything, test_profile_rewards, test_bughunt_systems, test_planting_gone.

`test_planet_achievements` checks: each of the twelve can be earned alone and lasts through a save; the keys and numbers are the ones the chapters write; a chapter that was passed by earns nothing; an old save earns only what it did; bases count on their own planet; pictures exist; all texts in six languages, in characters the fonts have; Steam gets exactly its list, and an unknown name is let go.

## The review

- The Steam part (`steam/steam_service.gd`, `tools/steam/`, `docs/steam/README.md`) was read: `steam_service.gd` and the export script whole, of the others every changed line. Nothing new is sent, uploaded, published or logged in, nothing personal is written. The only change in what Steam hears is less: the twelve are held back, and a refused name is not asked for again.
- Repaired: the missing picture; the wrong "0 / 16" in the Codex from afar, with a test.
- Merges without a clash with `team/playtest-yard-decor` (Full Catalogue: 18 kinds).
- Left as it was, older than this branch: "heart" (Room for Two, A Helping Hand, Four Paws on Tour) and "scoop" (First Scoop) are not drawn in `ui/research_icons.gd` either and show a plain dot, on the Steam pictures too.

## UNTESTED

- Earning one by playing its chapter to the end.
- The look of the Codex page with the new cards.
- The real Steam. Only a stand-in was asked.
- The translations were written with the names used so far and read by no native speaker.
- `export_steam_csv.py` was changed and not run (no Python here). The test compares its rule with the list.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
