Requested by Lucas

Needs a review. Tests asked for, no result yet.

# The folders named after helpers are gone from `systems/` (job F1)

**What was wrong**
`systems/fable/` and `systems/opus/` were named after the helpers who wrote them, with job numbers as folder names. Nobody new could tell what was in them, or that the game needs three of the four files.

**What changed**
A player notices nothing: files moved, code stayed the same.

| Was | Is now | Who uses it |
|---|---|---|
| `systems/fable/f051/signal_mask.gd` | `robots/sphere/signal_mask.gd` | the game: `robots/sphere/sphere_command.gd` and `signal_network.gd` |
| `systems/fable/f056/signal_network.gd` | `robots/sphere/signal_network.gd` | the game: `robots/sphere/sphere_command.gd` |
| `systems/opus/o122/recovery_candidates.gd` | `systems/recovery_candidates.gd` | the game: `systems/cradle_mode.gd`, and through it `ui/profile_picker.gd` |
| `systems/fable/f001/hire_ledger.gd` | `tests/support/hire_ledger.gd` | tests only: `test_fable_001`, `test_robots_every_planet`, `tools/fable/f001/interleave.gd` |

- Each `.uid` file moved with its script, unchanged.
- The preload lines in the six files that named the old paths. In `sphere_command.gd` (two lines) and `cradle_mode.gd` (one line) nothing else changed.
- Comments at the top of the moved files say what the file is for. They pointed to papers and a tool that no longer exist. One log note lost its job number.
- **Nothing was deleted**: all four files are used.
- `hire_ledger.gd` is no longer packed into the exported game, because `tests/` is left out there. No game script loads it.

**How the users were found**
`git grep` over every tracked file, binary ones too, for the folder names, the file names and the four uids. Only the lines above named them: no scene, no data file, no preload list. None of the four has a `class_name`.

**Other branches**
No unmerged commit since 22 December, on any branch known here, changes the four files (older ones were not looked at). `cradle_mode.gd` and `sphere_command.gd` are changed in others (`team/playtest-first-cut-again`, `team/playtest-load`, `team/safe-saves-profiles`, `team/playtest-bugs-robots`), so this branch touches only the preload lines there.

**How it was tested**
Asked for, no result yet: `test_every_test_loads`, `test_fable_001`, `test_robots_every_planet`, `test_command_survey`, `test_juno_pin`, `test_profiles`, `test_profile_page`, `test_beat`, `test_g4_save`.

**UNTESTED**
- The tests above, until their results are in.
- Starting the game, and an exported build.

**Left as it is**
`tools/fable/` and the tests `test_fable_001` and `test_fable_021` still carry the old names. They are outside this job, and `export_presets.cfg` names `tools/fable/*`.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
