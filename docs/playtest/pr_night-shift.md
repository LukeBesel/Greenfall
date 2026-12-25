Requested by Lucas

NOT READY: work in progress. No test has run yet.

## What is new

**"Night shift", a finished chapter for Anvil (`team/anvil-night`, pull request 387), brought up to date and given its words.** Furnace Row is awake, but the workers' streets behind it are still dark at night. Lumi puts three fuses into the old substation, walks cables from pylon to pylon, shares the current at an old switchboard, and throws the main switch at dusk. It comes after "Clean 30 hexes" and before base 5. Nothing is timed and nothing can be lost.

## What was wrong, and is repaired

- **New rocks and gardens could stand in its streets.** The land round Anvil's bases got many new pieces since the chapter was written, and that land asked nobody whether the ground was taken. The chapter now holds its ground before the land is planned.
- **The ball run at Furnace Row and the outposts could take the substation's place.** The same early hold keeps them off.
- **A save already past this point was thrown back.** The seven steps are now marked as joined later, as on Ochre: who already did the next step keeps his place on the card, and can still play the chapter.
- Nine scripts had no `.uid` file. The test of Anvil's story counted 12 chapters, there are 13.
- Five lines of WREN's said something the place does not show ("forty families"), or gave Kiln Street's dance hall to Furnace Row.

## What changed

- `planet/planets/anvil/night_shift.gd` (`hold_ground`), `night.json` (`free`), `night_words.gd`, new `.uid` files
- Outside the chapter: `planet/planets/anvil/hooks.gd` (one call), `anvil_outskirts_field.gd` (keeps off `ctx["free"]`), a comment in `foundry_trail.gd`, `tests/test_anvil_story.gd` (13 chapters)
- `data/planets/anvil/route.json` (`joined`, five lines)
- `tools/words/new/playtest-night-shift.json`: every text of the chapter in six languages
- `docs/planets/ANVIL_CHAPTERS.md`, section 3

## UNTESTED

Everything so far.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
