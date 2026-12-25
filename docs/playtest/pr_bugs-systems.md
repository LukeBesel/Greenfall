Requested by Lucas (bug hunt in the game systems).

Four promises in the game's own texts that the round world did not keep.

**What was wrong**

- The Settler set (three costly robot parts) promises "+5% speed, +6% work". Only the old flat robots read that perk; on the round world it gave nothing. The Locker did not mention it either.
- "Whole Family" said "Build 5 different kinds of robot." but wants all 11. "Sightseer" said "Visit 9 different kinds of landmark." but wants all 21.
- The Holo Halos ("a turning hologram halo on each robot") stood still on the round world.
- Wildlife visits wait until the player has taken a first photo. That was forgotten on every new planet, so the visits stayed away there until another photo was taken.

**What changed**

- `systems/designs.gd`, `systems/robot_design.gd`, `systems/robot_builder.gd`: the set's perk now counts in the speed and work numbers of every robot of the kind that wears it, near or far, as soon as the third part is fitted. "Looks only (no bonuses)" switches it off, like the other design bonuses.
- `ui/locker_editors.gd` (one line): a Settler part's card says what the whole set gives. A Haul Bug has no work number, so its card promises the speed only (one new sentence).
- `data/achievements.json` (two texts): "Build every kind of robot." and "Visit every kind of landmark.", as the Steam list already says. The goals are the same as before.
- `tools/words/polish/english-collect.json`: the two edits that would write the wrong texts back after a merge are gone.
- `systems/liveries.gd`: the halo turns on the round world's robots, also when only one robot kind wears it.
- `systems/locker_items.gd`: having learned to take photos travels with the player.
- Translations: `docs/playtest/words_bugs-systems.tsv`.

**Good to know**

Robots have a top driving speed on the round world. A robot that has reached it does not drive faster with the set. For a cleaner the picking up still gets faster; a Haul Bug at Mk IV gains nothing more from the set, as from any other speed bonus.

**How tested**

`tests/test_bughunt_systems.gd` is new. Results: not run yet.

**UNTESTED**

Nothing of this was looked at in a drawn game: how the halo looks while it turns, and whether the longer card text fits in every language.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
