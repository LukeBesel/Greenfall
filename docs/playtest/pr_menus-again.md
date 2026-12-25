Requested by Lucas

**State: needs a review.** What was still missing from `team/playtest-menus`.

## What was wrong

With the game in another language these stayed English:

- the small heading over the lost cat's posters, the time capsule's letter and the builders' notes (`story/eggs.gd`),
- the coats of the pets in the Locker: "Biscuit · Brown tabby" (`fauna/trail_cat.gd`).

## What changed

- `story/eggs.gd`: the three headings go through `tr()`. The poster's heading is translated before its numbers are put in.
- `fauna/trail_cat.gd`: the list of coats is marked for `tools/extract_strings.py`. The Locker asked for a translation already (`ui/locker_cats.gd:243`), but the words never reached the language files.
- `tools/words/new/playtest-menus-again.json`: 12 texts in six languages, taken over from the old branch. `locale/` is not in this branch: the words go in at the merge.
- New: `tests/test_paper_and_pet_words.gd`.

## Not taken over from `team/playtest-menus`

- "lantern robot" on Juno's panel after a change of language: that label is gone, and the panel is built anew each time it opens (`ui/glim_panel.gd:126`).
- Already in `team/update-one`: the lines under the goal (`story/free_play.gd:33-37`), the hover-sled (`player/vehicle.gd:55-57`), "Robot design" and the lines about the pets (`systems/designs.gd:212-261`), Juno's lock in the Locker (`systems/glim/glim_director.gd:143`), the telescope dome.
- "A   L E T T E R" over the treasures' letter: `ui/document_view.gd:86` translates it, and the words are in the language files (`locale/de.po:3872`).
- The additions to the screen check (`tools/ui_audit*.gd`). `team/update-one` has grown its own version with more screens. Only the search for English words and missing letters on the screen (`UIAudit.words`) is not in it. It is a test tool and would be a job of its own.

## How it was tested

**Not run yet**: the tests wait in the queue of this laptop.

## UNTESTED

- The drawn game: nobody looked at the papers or the Locker in another language with this branch.
- `tools/extract_strings.py` and `tools/words/check.py` were not run (no Python on this laptop). The test looks for empty words, lost numbers and letters the font lacks instead.
- The translations are machine drafts, not read by native speakers.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
