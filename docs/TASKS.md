# Lead board (22 Dec 2026)

**NEEDS FROM LUCAS**
- Before any paid release: seven songs were made on Suno's free plan, which does not allow commercial use (audio/songs/README.md lists them). Remake them on a paid plan, or pick replacements. Nothing else waits on this.

**In progress:** launch push with helpers, each on its own files.

**Exact next step:** merge the planting robots and the Planet 1 ending once the full test run passes, then the HUD and first-load work, then act on the later-game audit.

**Done on 22 Dec**
1. About 150 fixes from old branches; docs and folders tidied; Lumi and Juno stay as they are in the game (Lucas chose option A).
2. Junk sounds by material. Trash piles: six kinds, four sizes, piece by piece (data/trash_piles.json).
3. Landing pod, repair cart and workbench look worn and real. Skip tutorial in the pause menu.
4. Title, settings, profiles and Locker polish. All six languages complete.
5. Ten litter models from the art branch approved and merged.

**Queue, ranked by what a player notices**
1. Frame rate: the biggest piles and busy streets run well under 60 FPS at 1080p on the M5. Measure on a quiet Mac, then cut draw calls and triangles.
2. First launch freezes on the loading screen while shaders compile (being fixed).
3. Planting (Seedling) and watering (Drip) robots, unlocked by research (in test).
4. Planet 1 ending: film, numbers, credits, next-planet card (in test).
5. HUD, workbench, map and Crew page polish (being built).
6. New litter models in the street and piles (being built).
7. First robot takes about 12 minutes; 150 cubes at about 7 a bale. Try 90 and measure.
8. Mouse walk of the title screen fails in the tool; find out if the tool or the game is wrong.
9. Later-game audit (running), then its fixes.
10. macOS build, Steam screenshot list, check walks. No publishing without Lucas.

**Small leftovers:** Economy.lock_reason still names Ochre; Ochre "Dig" hints in data/planets.json; "Warming up 100%" while the loader fades; "0 seeds" in Save Profiles; dormant digging code; docs/ADJUSTING.md cites a muted sound.

Older open items: docs/archive/TASKS_2026-12-16.md. Base tag: `before-big-push`.
