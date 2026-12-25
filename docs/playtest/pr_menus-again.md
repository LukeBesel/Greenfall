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
- Four lines of the goal card, the hover-sled's upgrade and Juno's lock in the Locker came to `team/update-one` with other branches.
- The additions to the screen check (`tools/ui_audit*.gd`). `team/update-one` has grown its own version with more screens. Only the search for English words and missing letters on the screen (`UIAudit.words`) is not in it. It is a test tool and would be a job of its own.

## How it was tested

RESULTS

## UNTESTED

- The drawn game: nobody looked at the papers or the Locker in another language with this branch.
- `tools/extract_strings.py` and `tools/words/check.py` were not run (no Python on this laptop). The test looks for empty words, lost numbers and letters the font lacks instead.
- The translations are machine drafts, not read by native speakers.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
