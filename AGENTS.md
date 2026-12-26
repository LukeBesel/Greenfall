# Greenfall · start here

Read the brief for your assignment before choosing a branch. The repository is public. Keep personal details, credentials and local paths out of files and pictures.

## Find the current work

**Astra studio, 26 Dec 2026.** Read the [orders on `team/astra-tasks`](https://github.com/LukeBesel/Greenfall/blob/team/astra-tasks/docs/ASTRA_TASKS.md) and [claims on `team/astra-status`](https://github.com/LukeBesel/Greenfall/blob/team/astra-status/docs/ASTRA_STATUS.md) on those branches. Check the newest replies and reserved files. Claim one job before editing. Schedule jobs that share files in sequence. Start from the newest `team/update-one`, push only your assigned `team/astra-<job>` branch and open one draft PR into `team/update-one`. Claude merges.

Record the commit, evidence, tests and remaining checks on the status branch. Where a command runner is unavailable, **CODE READY** requires a second reader and data checks. List every unrun check.

**Standing team.** [TASKS.md](docs/TASKS.md) is the lead board. Check the relevant request and log in [the docs index](docs/README.md) and read `git log --oneline -20`. Local `lead`, `art` and `qa` track their respective `team/` branches. Only the lead merges into `lead`. Respect file ownership unless a current assignment explicitly delegates a file.

| Role | Standing ownership |
|---|---|
| Lead | Game code, scenes, UI, shaders, lighting, settings, this file, lead board and request files, `assets/claude/` and `docs/bakeoff/claude/` |
| Art | Other work in `assets/`, `docs/bakeoff/codex/` and ART_LOG |
| QA | Tests, the data listed in QA_REQUESTS, QA_LOG, PACING and small fixes under about 30 lines |

**Never push to `main` or `claude/**`.** Those pushes trigger the public [build workflow](.github/workflows/build.yml) and can replace `latest`. No force pushes, branch deletion, release, Steam changes, spending, sign-ups or deletions outside this repository. Route owner decisions to the lead for NEEDS FROM LUCAS on the lead board. Continue other available work.

## Find the code

[Boot](scenes/boot.gd) opens the title. [SliceOrbit](scenes/slice_orbit.gd) builds the globe. Search existing code and tests first. [Architecture](docs/ARCHITECTURE.md) covers saves and planet travel. Use [Adjusting](docs/ADJUSTING.md) for tuning and [UI style](docs/UI_STYLE.md) for screens. The archive is history.

- Lumi is often `Patch` in code and Juno is `Glim`. Patch is also a colour scheme. Lumi, Juno and WREN use he/him. Keep Lumi and Juno's looks. No digging, gold rings, timed salvage surges, planting by Scoopies or designs resembling known characters.
- Keep effects calm and materials realistic. Existing models live in `art/`. New art goes in `assets/` for lead integration. Keep bakeoff work out of the game. Record outside and generated asset sources and licences in [ASSET_SOURCES.md](docs/ASSET_SOURCES.md).
- Put numbers in `data/` and player text through `tr()` with [six translations](docs/LOCALIZATION.md). Preserve saved IDs and old saves. Format changes need a migration and tests. Commit generated `.uid` and `.import` sidecars with their files.

## Check the change

Use **Godot 4.7.2** from the repository root with `godot` on PATH. Keep the game playable at every commit. Fix the shared cause, check the reported case and another, then launch and look before committing. Report unrun checks as **UNTESTED**.

| Task | Command |
|---|---|
| Import a new checkout or changed assets | `godot --headless --path . --import` |
| Play through the title | `godot --path .` |
| Fresh globe without the intro or slot writes | `godot --path . -- --fresh --orbit --no-intro` |
| GUT and walks | `tools/run_tests.sh` |
| One walk | `tools/check_exit.sh --only=walk_map` or list with `--list` |

Before handing out a build, check the export and its log. See [Tools](docs/TOOLS.md) for platform limits, export templates and screenshots.
