Requested by Lucas

# Juno has his own words at every base of Ochre, Tidewell and Anvil (B16, B17, B18)

State: needs a review.

**What was missing**
On Rime Juno says something of his own at each base: when nothing is built yet, when the hexes round the landmark are cleared, and when the landmark can be woken. On Ochre, Tidewell and Anvil he said the same three general lines at all 37 bases ("Nothing is set up here. Let's build the trash bin first."). No other file had lines for these moments.

**What is new**
- Three lines for each base: Ochre 7 bases and 21 lines, Tidewell 11 and 33, Anvil 19 and 57. Together 111 lines, none twice.
- Each line fits only its base: what stands there, what happened there, or the job Lumi has just done there. Each one still names the thing to do, because the player can ask Juno for the task again.
- **A repeat is gone.** When Lumi flew to a base early, and the planet passed its next mark while cleaning there, the card changed from the visit to its own step. Juno then said the same line for this base again. Now each of these lines comes once by itself, on Rime too. Asked for the task, he still says it again.

**What changed** (files)
- `data/planets/ochre/base_lines.json`, `data/planets/tidewell/base_lines.json`, `data/planets/anvil/base_lines.json` (new). The game already reads this file for any planet.
- `systems/glim/base_lines.gd`: `owns()`, eight lines, tells whether a line is one of the base's own.
- `systems/glim/glim_guide.gd`: at the end of `town_cue()` such a line is remembered by base, not only by step.
- `tools/words/new/playtest-base-lines.json`: all 111 lines in six languages. `locale/` is not touched.
- `tests/test_base_lines.gd`: now for all four planets.
- No numbers, no steps, no save format changed.

**When he keeps quiet**
The lines go the same way as all of Juno's directions, so they wait for films, races, open screens, WREN and other speech, and are not lost.

**How it was tested**
- Asked for, no result yet: `test_base_lines`, `test_glim_guide`, `test_planet_files`, `test_l10n`, `test_rime_tale_words`.
- `test_base_lines` checks: every base has its three lines and each names its landmark; Juno really says each one, once, also after a save and load; an early visit that becomes the step does not bring it again; he waits for a film, a race and WREN; no line repeats what the card or the arrival title says; every line has its six translations.

**UNTESTED**
- Nobody has heard these lines in the drawn game.
- The translations were not read by a native speaker, and `tools/words/check.py` was not run (no Python on this laptop). A small script checked them instead: every text has six languages, the landmark has the name the game uses, and every Japanese and Chinese character is already used in the game.
- Until the words are merged, the lines show in English in the other languages.

**Seen while reading, not changed here**
- `glim_guide.gd`, `town_cue()`: the tip about hiring a Haul Bug uses the name of the "clear" line. At a base where the tip is said, the base's own "clear" line is never heard.
- The two lines about outposts ("This outpost needs repairs. Follow me!" and "Let's clear the marked hex so we can repair the outpost.") are the same at every base of all planets.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
