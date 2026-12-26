Requested by Lucas

READY. Reviewed by a second helper. Job F4: where does every file in the game come from, and may we sell it? Nothing in the game changes. No game test was needed or run.

**What is new**

- `tools/asset_sources.js` prints files without a source, entries without a file, licences the game cannot be sold with, recordings nobody listed, and names a licence asks for that `docs/CREDITS.md` does not have. Run `node tools/asset_sources.js`; it ends with 1 while something is missing. It is written for Node, because this laptop has no Python, and needs no packages.
- `docs/ASSET_SOURCES.md` had notes by date, but no list one could check. It now begins with a table of every file, by folder, with licence and proof, and a second table of what nobody has written down. No source or licence was guessed.
- `docs/TOOLS.md`: one line about the tool.
- `tools/fetch_assets.py` no longer throws the fonts and the CD covers out of `docs/CREDITS.md`: it writes only the rows of the table, and an asset Poly Haven gives no answer about keeps its row.

**In the game: 2,084 files** (1,066 pictures, 491 model files, 517 sounds and songs, 10 fonts) and 447 shaders. 1,159 of the files are from outside, or mixed from outside recordings.

**What is missing, the worst first**

1. **Seven songs may not be sold.** Lucas made them on Suno's free plan, "personal, non-commercial use only": greenfall_main, fall_of_lm1, clean_sweep, morning_shift, sunbaked (970408b8e), dune_caravan, strip_mine_shuffle (cf0a11e12). Known before; `tools/steam/check_release.py` already holds them back. Lucas has to decide: buy the rights or replace them.
2. **Two sounds on Rime have no known maker or licence:** `audio/planets/rime/wind.ogg` (Freesound 117136) and `tread.ogg` (842553). ab64a7377 put them in place of two listed recordings and says "sources logged", but the list kept the old two. No commit names their makers. Somebody has to read both pages. If one is not CC0, the mixes from before (commit d31d17c10) are in git, made of two recordings that were listed as CC0.
3. **Three shaders name Inigo Quilez (a heart, a noise, mountains), without a page or licence:** `art/shaders/lumi_eyes.gdshader` (e643ce61c), `bot_face.gdshader` (3d4c79c8a), `planet_lib.gdshaderinc` (9e1221344). The commit messages say nothing about it.
4. **13 pictures in `art/kit/decals` are lettered in DejaVu Sans Bold** (acebaad53). That font's licence is not in the repository. Lettering them again in Barlow, which we have, would settle it.
5. **93 shaders share three small random-number formulas** (constants 0.1031, 0.3183099, 43758.5453). No file says where they were copied from.
6. Not in the game, but in this public repository: the goal pictures in `art/concept` and `docs/reference`, and the website's logos. Who made them is not written.

Eleven songs of our own are marked "own work, not yet re-rendered to confirm" in `docs/steam/music_rights.json`.

**The Licenses page in the game** (Settings, Gameplay, Licenses) is made from `docs/CREDITS.md` and shows the same: all 99 models and 36 ground textures from Poly Haven, Quaternius, the CD covers, and the three fonts with their licence texts. No name that a licence asks for is missing. Two things there are not quite true, and I left them for Lucas:

- "synthesised music and sound … are original to Greenfall": most sounds are mixed from recordings that people gave away (CC0). They ask for no credit.
- "Music by Lucas" says nothing about Suno.

The draft of the AI notice in `docs/steam/STORE_TEXT.md` names the music and the CD covers, but not the pictures of the cubes and Parts in `assets/currency`, which were made with ChatGPT.

**How it was tested**

- `node tools/asset_sources.js --self-test`: 23 checks passed. It plants each kind of fault in a small made-up repository and looks whether it is found.
- `node tools/asset_sources.js` on this branch with the newest `team/update-one` (80a694ee8): 0 files without an entry, 0 entries without a file, 0 names missing, 2 recordings without an entry, "MISSING: 7 things to settle". Two of the 7 are the sounds of point 2, which stand in both lists.

**What the review did**

- Listed, for every picture, model, song and font called "own", the commit that brought it in, and read those messages (all folders, more than the 40 asked for). Searched the build scripts for outside pictures, models and fonts. Found no file wrongly called "own". For the models of the art workspace there is only its own word ("no outside sources"), no script.
- The animals sculpted today had no rows: 252 files (249 bodies and skins, Anvil's goat and kid, `built_anvil.res`). They have them now. All are made by our own scripts. The rocket paints, the robots' small things, Tidewell's sea, Bellford's windows and the new visions brought no pictures, models or sounds, only code; their 19 new shaders name nobody.
- Looked for the makers of the two Rime sounds in all commit messages and in the history of the papers on sounds and credits: nothing there. Found the old mixes to fall back on.
- The tool now finds three copied formulas instead of one, so 93 shaders and not 48.
- Repaired `tools/fetch_assets.py`.

**UNTESTED**

- `tools/fetch_assets.py` was not run: this laptop has no Python. The same steps, written in JavaScript, gave back the present `docs/CREDITS.md` line for line, with and without answers from Poly Haven (the three animals move to the end of the table).
- No web page was opened: that a written licence is right was not checked again.
- "own" in the table rests on our scripts, notes and commit messages, named in the last column. No model or picture was built anew to compare it.
- The Licenses page was read in the code, not looked at in the running game.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
