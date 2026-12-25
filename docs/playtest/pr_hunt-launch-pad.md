Requested by Lucas

# Workbench, Launch pad: the upgrade button follows the wallet

**What was wrong**
The Launch pad's panel was made once and kept for as long as its row stayed chosen, also while the workbench was shut. A player who came back with enough cubes found the button still grey, with the old shortage on it, and had to choose another row first. Found by reading the code.

**What changed**
- `ui/rockets_panel.gd`, `refresh_if_changed`: the panel is made again when the rocket, the shortage, the flight's price or the readiness to launch has changed. The controller's place on the button is kept.
- `ui/list_detail.gd`: asks for that at every refresh, as it does for the Fabricator.
- No new words. Saves need no migration.

**How it was tested** (Windows, Godot 4.7.2, without a window, a user folder of its own for each run; on team/update-one f7eff10b7 together with five other small repairs, `team/playtest-hunt-*`)
- New test in `tests/test_rocket_tiers.gd`. Without the repair it failed: enough cubes, and the button still said "You still need 8 000 cubes."
- With the repair: `test_rocket_tiers` 10 of 10, `test_ui2` 15 of 15.

**UNTESTED**
- The workbench by hand: leaving with too little, coming back with enough.
- That the controller's place is kept: written, no test for it.
- The exported game with this repair.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
