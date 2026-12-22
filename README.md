# Greenfall

A 3D cleanup game in Godot 4.7.2. Lumi, a small worn robot, and his floating companion Juno are stranded on the polluted planet Verdance. You clean up trash by hand, build robots that do it for you, restore six bases and earn the flight home. Four more planets follow.

**Working on it (person or AI)?** Read these three, in this order:

1. [AGENTS.md](AGENTS.md): the rules, who owns what, how to run and check the game.
2. [docs/TASKS.md](docs/TASKS.md): what is being done now and the exact next step.
3. [docs/README.md](docs/README.md): which document answers which question.

**Just playing?** See [docs/PLAYTEST.md](docs/PLAYTEST.md).

## Where things are

| Folder | What is in it |
|---|---|
| `scenes/`, `autoload/`, `core/` | The world scene, the always-loaded services (saves, audio, settings, economy) and shared helpers |
| `player/`, `robots/`, `fauna/`, `plants/` | Lumi, his crew, animals, plants |
| `planet/` | The round world, towns, junk, water, sky |
| `automation/`, `systems/` | Machines, bases, rockets; research, goals, Juno, upgrades |
| `story/`, `ui/`, `audio/` | Films, WREN, goals; every screen; music and sound |
| `data/`, `locale/` | Every number and all text data; translations |
| `art/` | Existing models, materials and shaders used by the game |
| `assets/` | New art from the current push, wired in by the lead |
| `tests/`, `tools/` | Automated tests; checks, walks and screenshot tools ([docs/TOOLS.md](docs/TOOLS.md)) |
| `docs/` | Current documents; `docs/archive/` is history only |
| `steam/`, `website/`, `studio/`, `screenshots/` | Steam wrapper, the web page, art review notes, tool output |
