Requested by Lucas

Not ready yet: the first test run on the real planet has no result, the translations are being written.

**Needs `team/playtest-clean-marks` first** (the shared part, `systems/marks/`). That branch is merged in here, together with the newest `team/update-one`. One conflict came up, in `scenes/slice_orbit.gd` right after `OrbitSites.attach(self)`: both lines stay, `CleanMarks.attach(w)` and then `PlanetHooks.forget()`. The same conflict will come when the shared part is merged.

## What is new

Tidewell gets something new at fifteen "Clean N%" steps. Each is a thing that stands for good, has a short moment the first time Lumi is there, and something small to do with E. Together they tell one story: **the sea sorts lost boots.** A left boot bends the other way, so it drifts to the other side. It also explains the game's old joke that every boot Lumi finds is a left one.

| Clean | Base | What stands there |
|---|---|---|
| 2% | Saltpan Landing | a lost boot upside down on a post, for its owner to see |
| 4% | North Quay | a rack with ten pegs and five boots, all left |
| 6% | Old Ferry Dock | a mat with two painted prints and one boot |
| 10% | The Ore Barge | WREN's rain gauge, a big boot |
| 15% | Coral Reach | a small slide: send striped boots off to sea, the board counts them |
| 20% | Bell Moorings | WREN's chart: left ones drift left, right ones right |
| 25% | Pim's Hill | a boot for a weathercock |
| 30% | Sunk Pier | a crate of left boots, packed for the far side |
| 40% | Kelp Shallows | the striped boots have come ashore, three to six, as many as were sent |
| 50% | Far Rig | a raft with a wall of right boots |
| 60% | Sunk Pier | the first pair, one yellow and one red |
| 70% | Tern Rocks | three boots as nest boxes |
| 75% | The Ore Barge | a shelf: take a pair, bring a pair |
| 90% | Bell Moorings | a pair in every size |
| 100% | Saltpan Landing | the first boot leaves its post and stands beside its other half |

Earlier places change later: the empty pegs and the empty print fill up, the crate gets nearly empty, the post gives its boot away.

No new characters, no prices, no rewards, no timer. Nothing is on the ground before its share is reached.

## What changed

- `data/planets/tidewell/marks.json`: the list with its lines and invitations.
- `planet/planets/tidewell/marks/`: a script for each mark; `boot_mark.gd` (places on the decks, small moves) and `boot_props.gd` (the boots, built in code from kit parts, no outside files).
- `tests/test_tidewell_marks.gd`: builds the real planet, checks that each mark is planned before the trash, stands on something solid with nothing in its way, plays to its end, answers E, and stands again after save, quit and Continue.
- `tools/words/new/playtest-marks-tidewell.json`: six languages.

The marks stand on decks and rafts, because sandbanks have nothing solid under them. Far Rig has no deck that carries Lumi, so its mark brings a small raft of its own.

## Tests

`test_tidewell_marks`, `test_clean_marks`, `test_clean_marks_saves`: asked for, no result yet.

## UNTESTED

- How it looks and sounds: no picture has been taken, nobody has walked there in the drawn game.
- Whether a boot, a board or a lamp cuts into something that is drawn but not solid.
- The other languages on the shelf's board and in the message bar.
- Frame time on a weak laptop. Each mark is one merged mesh and at most twelve small moving ones.

Needs a review.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
