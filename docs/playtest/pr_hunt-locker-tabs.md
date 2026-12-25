Requested by Lucas

# Locker: a cabinet paid for at a far base opens, and its tab keys do no harm

**What was wrong**
A Locker built at a far base before the one at home was paid for, but the page still said to build one at the workbench. E, Q, RB or LB on that page called a function on nothing. In the editor that is a script error; in the exported game it may end the program. Found by reading the code.

**What changed**
- `ui/locker_panel.gd`, `is_open_for`: any cabinet counts, at home or at a far base (`LockerCabinet.owned()`, the rule the rest of the game already uses).
- `next_tab`: does nothing when the page has no tabs.
- No new words. Saves need no migration.

**How it was tested** (Windows, Godot 4.7.2, without a window, a user folder of its own for each run; on team/update-one f7eff10b7 together with five other small repairs, `team/playtest-hunt-*`)
- New test in `tests/test_locker_interface.gd`. Without the repair it failed: no tabs although a Locker was paid for, and "Cannot call method 'grab_focus' on a null value" at each tab key.
- With the repair: `test_locker_interface` 6 of 6, `test_locker_fit` 4 of 4.

**UNTESTED**
- That the exported game really ended there: concluded from the code, not seen.
- Building the first Locker at a far base by hand and opening it with E.
- The exported game with this repair.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
