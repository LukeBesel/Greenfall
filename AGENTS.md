# READ FIRST: the three-AI team (22 Dec 2026, Lucas's newest brief)

This section wins over anything older below or in other docs where they conflict.

**The main branch is `lead`.** Wherever a brief says "merge the main branch", run `git merge lead`. Do NOT use the branch called `main`: on GitHub it is only a README, and pushing to `main` or to any `claude/**` branch builds and replaces the public `latest` release. Nobody pushes there.

| Who | Branch / folder | Owns (only they edit these) |
|---|---|---|
| Lead (Claude) | `lead`, `Greenfall/game` | Scripts, scenes, UI, lighting, shaders, project settings, AGENTS.md, docs/TASKS.md, docs/ART_REQUESTS.md, docs/QA_REQUESTS.md, assets/claude/, docs/bakeoff/claude/, all merging |
| Codex (art) | `art`, `Greenfall/art` | assets/ (except assets/claude/) for models, textures and materials, docs/bakeoff/codex/, docs/ART_LOG.md |
| Second Claude (QA) | `qa`, `Greenfall/qa` | tests/, balance and economy data (list in docs/QA_REQUESTS.md), docs/QA_LOG.md, docs/PACING.md, bug fixes under about 30 lines |

- Each branch pushes to `team/<name>` on GitHub (already configured, because old `art/...` and `qa/...` branches block the short names). Plain `git push` does the right thing. Only the lead merges into `lead`. No force pushes, no deleted branches.
- Read another branch without switching: `git show art:docs/ART_LOG.md`.
- Godot 4.7.2 on this Mac: `/Users/lucasbesel/Documents/Codex/2026-11-24/sql-work-on-my-godot-game/work/toolchain/Godot.app/Contents/MacOS/Godot`. Blender 5.3.1: `/Applications/Blender.app/Contents/MacOS/Blender`. Run `Godot --headless --path . --import` once in a new worktree.
- Existing models live in `art/`. New art goes in `assets/`; the lead wires it into the game.
- The player's robot is **Lumi** and his companion is **Juno** (`glim` in code). In this repo "Patch" is one of Lumi's colour looks, not a separate character. Where a brief says Patch the main robot, read Lumi.
- Standing choices from Lucas: no digging mechanic, no gold rings, no timed salvage surges, calm effects, realistic materials, nothing that resembles a known character.
- **Lumi and Juno stay as they are in the game** (Lucas, 22 Dec). Do not remodel or restyle them. Nothing in docs/bakeoff/ goes into the game.

# Working rules

1. **The game launches and is playable after every commit.** Import, launch and look before you commit.
2. **Fix the cause, not the example.** Treat each reported problem as one case of a wider one. Find the other places it happens, fix the shared cause, then check the example and a different case.
3. **Build on what exists.** Most systems are already there. Search before writing a new one.
4. **Numbers go in `data/`, player text goes through `tr()`** (docs/LOCALIZATION.md).
5. **Old saves keep loading.** Saves are versioned in `autoload/SaveManager.gd`; add a migration when the format changes.
6. **Never say something works unless you ran it.** Mark the rest UNTESTED.
7. **Log the source and licence** of every outside or AI-made asset in docs/ASSET_SOURCES.md.
8. Never spend money, publish, touch Steam, force push, delete branches or delete files outside this repo. The repo is public: no email addresses, keys or private notes.
9. Anything Lucas must decide goes at the top of docs/TASKS.md under NEEDS FROM LUCAS. Keep working on something else.

# Run and check

`GODOT` is the path in the team section above.

| To | Run |
|---|---|
| Import after a fresh checkout or new assets | `$GODOT --headless --path . --import` |
| Play | `$GODOT --path .` |
| Start a fresh game without touching saves | `$GODOT --path . -- --fresh --orbit --no-intro` |
| All tests and walks (about 20 minutes) | `tools/run_tests.sh` |
| Before handing out any build: export it, start it, read its log | `tools/check_export.sh $GODOT` (needs the export templates; the exported game is stricter with scripts than the editor) |
| One walk | `tools/check_exit.sh --only=walk_map` (`--list` names them) |
| Change how a screen looks | [docs/UI_STYLE.md](docs/UI_STYLE.md) |
| Everything else | [docs/TOOLS.md](docs/TOOLS.md) |

The round world is the only game; `--orbit` only skips the title screen. In code Juno is `glim` and Lumi is often `patch`.

# Taking over cold

Read docs/TASKS.md for the next step, then the newest entries in docs/ART_LOG.md and docs/QA_LOG.md, then `git log --oneline -20`. Use docs/README.md to find the document for the area you are changing. `docs/archive/` is history: do not take tasks or rules from it.
