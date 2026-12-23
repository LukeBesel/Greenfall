# Merge queue: which pull request waits on what

Kept by the thread "Get finished work into the game". Last changed 23 Dec 2026, 18:41 UTC. GitHub is right where the two differ.

Only the lead pushes `team/lead` and builds the apps. Batches are put together and tested before that. Each batch holds the one before it.

| Batch | Branch | Holds | State |
|---|---|---|---|
| Seventeen | `team/batch-seventeen` | PRs 285, 222, 287, 276, 228, 288, 289, 290 | tested, with the lead |
| Eighteen | `team/next-batch` | PRs 291, 281, the newest texts of 222, `team/looks-one` | unit set passed; play-throughs running. Goes to the lead as part of nineteen |
| Nineteen | `team/batch-nineteen` | PRs 292, 293, 268 | unit set passed (4,794 tests); play-throughs running. Not run on a Mac. Anvil's story after base 16 not yet played to its end |
| Twenty | `team/batch-twenty` | PRs 294, 295, and the fixes `team/bug-hunt-landmark-bale`, `-two-robots`, `-order-price`, `-design-cards-title`, `-far-visitor`, `-curiosity-count` | merged, tests after nineteen. New texts still English only |

## Not in a batch yet

| PR | Branch | Waits for |
|---|---|---|
| 269, 274 | `team/fewer-pipelines`, `team/title-still` | the lead's timing of a first start on the Mac. They go in together, never 269 alone |
| 273 | `team/patched-mac-engine` | **a decision by Lucas. Do not merge** |
| 254, 180 | `team/gpu-stress-tools`, `team/gpu-light-renderer` | stay drafts (graphics hang on the Intel MacBooks) |
| 296 | `team/late-goals` | its thread: prices are placeholders until late income is measured |
| 297 | `team/tidewell-ferry` | the Tidewell thread, which puts it in with its other chapters (clashes with 295 in route.json, chapters.json and hooks.gd) |
| none yet | `team/words-tools`, then `team/words-<part>` | the writing thread. `words-tools` goes in first; after a clash run `tools/polish_words.py` |
| 195 | `team/simple-keys` | nothing: its game changes are in team/lead, only three id files are left |
| 187, 265 | `team/planet-sounds`, `team/cradle-answers` | nothing: fully in team/lead, can be closed |
| none yet | `team/planet-hours`, `team/planet-finishes`, `team/looks-ways-*`, `team/screens`, `team/rime-chapters`, `team/ochre-m-*` | their threads to open a pull request |
| none yet | `team/ochre` | its thread (test player finds its way over slopes) |
| none yet | `team/rime-long` | its thread (fewer hexes at bases 3 and 4, 2% instead of 3% on the card) |

## How a batch is merged

1. Branch from the newest `team/lead`, or from the batch before it. Merge one pull request at a time.
2. Clash in `locale/`: take either side, then run `python3 tools/extract_strings.py`. All six languages must be complete afterwards.
3. Clash in `tools/words/ready.json`: keep the entries of both sides.
4. Compare `data/planets/anvil/planet.json` with its own branch. Git can merge it into broken JSON without reporting a clash.
5. Run `godot --headless --import --path .` twice, then `tools/run_tests.sh`. Run each failure again alone before calling it a fault.
