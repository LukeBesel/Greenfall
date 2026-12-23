Requested by Lucas (job 18 of docs/PLAYTEST_TASKS.md)

**State: in progress.** The newest version (team/lead 4d873be9 merged) has not been imported, tested or started on this branch yet: it waits for its turn on the laptop. All results below come from the version before that merge.

## What was wrong

| What the player saw | Where | State |
|---|---|---|
| The small headings over posters, letters, the time capsule and the clipboard were English in every language | papers | fixed, test added, test not run yet |
| The coats of the pets ("Brown tabby", "Corgi pup" ...) were English in every language | Locker | fixed, test added, test not run yet |
| "lantern robot" beside JUNO stayed English after the language was changed during a game | Juno's upgrades | fixed, test added, test not run yet |
| "/ Esc close" under a paper stayed English after the language was changed during a game | papers | already fixed on team/lead by `ui/relabel.gd`; not looked at again yet |

Pictures from before the fixes: `s18_fr_juno_before.jpg`, `s18_fr_paper_before.jpg`. How the screens look otherwise: `s18_de_workbench.jpg`, `s18_fr_botbay.jpg`.

## Screens by language and size

1920x1080 has the same layout as 1280x720, only sharper (the game scales every 16:9 window from 1280x720). It still gets its own run.

"0" means the check found nothing cut off, off the screen, overlapping or left in English, and the picture was looked at. "0*" means the same check, but the picture was not looked at. Laptop with the interface at 100 %, Low quality.

| Screen | German 1280x720 | French 1280x720 | German, French 1920x1080 | Spanish, Portuguese, Japanese, Chinese, both sizes |
|---|---|---|---|---|
| Title | not measured (loading picture still up) | not measured (same) | in progress | in progress |
| Settings, 6 tabs | 0 (Basics, Audio, Controls 0*) | 0 (Basics, Audio, Gameplay 0*) | in progress | in progress |
| Pause menu | 0 | 0 | in progress | in progress |
| Map | 0 | 0 | in progress | in progress |
| Star system map | 0 | 0* | in progress | in progress |
| Workbench, 3 pages | 0 (Requests 0*) | 0 | in progress | in progress |
| Bot Bay | 0 | 0 | in progress | in progress |
| Locker | only the "build it first" card, 0 | only that card, 0* | in progress, with the Locker built | in progress |
| Juno's tabs | pictures only (Codex tab not looked at): "lantern robot" | pictures only (Codex and Map tabs not looked at): "lantern robot" | in progress | in progress |
| Goals | picture only: fine | picture only: fine | in progress | in progress |
| Codex, 6 tabs | 0 (Stats 0*) | 0 (Achievements and Stats looked at, the rest 0*) | in progress | in progress |
| End card and the page of numbers | 0 | 0 | in progress | in progress |

Language files, read by a script: 6,548 texts in each of the six languages, none missing, none empty, no broken placeholder.

## For Lucas to decide, not changed

- 33 of the 92 song names are English in all six languages ("Old Town at Rest", "Morning Shift"), the other 59 are translated. In Juno's music they stand side by side. Either all or none would look right.
- The yellow button that starts a research project says "Forschung" / "Recherche" (the noun), because it shares its text with the tab. A verb needs a text of its own.
- Numbers keep the English point ("+0.50", "96.0 kg", "999.99T") in German and French, and "0 %" and "0%" both appear.
- For a native reader: French switches say "On" / "Off"; the Chinese word for the raccoon's coat is a makeshift, because the game's font has no picture for the usual word. The new texts are machine drafts.

## What changed

- 13 new texts in all six languages, by hand.
- `ui/relabel.gd` also finds a text that has spaces round it.
- The screen check (`--ui-audit`) also covers the Bot Bay, Juno's tabs, the end card and the window that asks for a name. It reports English left in another language and letters the font lacks, waits until the title's menu is up, and prints a table (`--ui-audit-table`).

## How it was tested

On the version before the last merge:

- 42 tests of the screen check, texts, title menu and free play: 41 passed. The one failure was the missing Chinese character for the raccoon; the word is changed since, not run again.
- 67 tests of designs, pets, Locker, Juno, treasures and the ending: all passed.
- The game was started twice (in a game and on the title), 1280x720, German and French.

## UNTESTED

- Everything on this branch since the merge of 4d873be9: import, tests, start of the game.
- Everything marked "in progress" above.
- Starting on a Windows set to another language. Windows on the laptop stays as it is. A test covers which language is chosen for which Windows setting.
- Typing an accented and a Japanese name: a check is written, not run yet. A real Japanese keyboard input window stays UNTESTED.
- The star, tick and circle signs come from a Windows font. On a system without such a font they may be missing.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
