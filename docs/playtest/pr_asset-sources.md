Requested by Lucas

READY, needs a review. Job F4: where does every file in the game come from, and may we sell it? Nothing in the game changes. No game test was needed or run.

**What is new**

- `tools/asset_sources.js` prints files without a source, entries without a file, licences the game cannot be sold with, recordings nobody listed, and names a licence asks for that `docs/CREDITS.md` does not have. Run `node tools/asset_sources.js`; it ends with 1 while something is missing. It is written for Node, because this laptop has no Python, and needs no packages.
- `docs/ASSET_SOURCES.md` had notes by date, but no list one could check. It now begins with a table of every file, by folder, with licence and proof, and a second table of what nobody has written down. No source or licence was guessed.
- `docs/TOOLS.md`: one line about the tool, and a warning. `tools/fetch_assets.py` writes `docs/CREDITS.md` anew and drops the fonts and the CD covers.

**In the game: 1,827 files** (900 pictures, 400 model files, 517 sounds and songs, 10 fonts) and 428 shaders. 1,159 of the files are from outside, or mixed from outside recordings.

**What is missing, the worst first**

1. **Seven songs may not be sold.** Lucas made them on Suno's free plan, "personal, non-commercial use only": greenfall_main, fall_of_lm1, clean_sweep, morning_shift, sunbaked (970408b8e), dune_caravan, strip_mine_shuffle (cf0a11e12). Known before; `tools/steam/check_release.py` already holds them back. Lucas has to decide: buy the rights or replace them.
2. **Two sounds on Rime have no known maker or licence:** `audio/planets/rime/wind.ogg` (Freesound 117136) and `tread.ogg` (842553). ab64a7377 put them in place of two listed recordings and says "sources logged", but the list kept the old two. Somebody has to read both pages. The two old rows are gone, as no recipe mixes them.
3. **Three shaders name Inigo Quilez, without a page or licence:** `art/shaders/lumi_eyes.gdshader` (e643ce61c), `bot_face.gdshader` (3d4c79c8a), `planet_lib.gdshaderinc` (9e1221344). The commit messages say nothing about it.
4. **13 pictures in `art/kit/decals` are lettered in DejaVu Sans Bold** (acebaad53). That font's licence is not in the repository.
5. **48 shaders share the same small random number** (constant 0.1031). No file says where it was copied from.
6. Not in the game, but in this public repository: the goal pictures in `art/concept` and `docs/reference`, and the website's logos. Who made them is not written.

Eleven songs of our own are marked "own work, not yet re-rendered to confirm" in `docs/steam/music_rights.json`.

**The Licenses page in the game** (Settings, Gameplay, Licenses) is made from `docs/CREDITS.md` and shows the same: all 99 models and 36 ground textures from Poly Haven, Quaternius, the CD covers, and the three fonts with their licence texts. No name that a licence asks for is missing. Two things there are not quite true, and I left them for Lucas:

- "synthesised music and sound … are original to Greenfall": most sounds are mixed from recordings that people gave away (CC0). They ask for no credit.
- "Music by Lucas" says nothing about Suno.

The draft of the AI notice in `docs/steam/STORE_TEXT.md` names the music and the CD covers, but not the pictures of the cubes and Parts in `assets/currency`, which were made with ChatGPT.

**How it was tested**

- `node tools/asset_sources.js --self-test`: 23 checks passed. It plants each kind of fault in a small made-up repository and looks whether it is found.
- `node tools/asset_sources.js` on this branch with the newest `team/update-one` (bbb6f229f): 0 files without an entry, 0 entries without a file, 0 names missing, 2 recordings without an entry, "MISSING: 7 things to settle". Two of the 7 are the sounds of point 2, which stand in both lists.

**UNTESTED**

- No web page was opened: that a written licence is right was not checked again.
- "own" in the table rests on our scripts, notes and commit messages, named in the last column. No model or picture was built anew to compare it.
- The Licenses page was read in the code, not looked at in the running game.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
