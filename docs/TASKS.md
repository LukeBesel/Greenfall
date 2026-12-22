# Lead board (22 Dec 2026)

**NEEDS FROM LUCAS**
- Before any paid release: seven songs were made on Suno's free plan, which does not allow commercial use (audio/songs/README.md lists them). Remake them on a paid plan, or pick replacements. Nothing else waits on this.

**In progress:** launch push with helpers, each on its own files.

**Exact next step:** merge the first-load work and the new litter in the streets when their helpers report, then measure the frame rate on a quiet Mac and cut the cost of piles, then act on the later-game audit.

**Done on 22 Dec**
1. About 150 fixes from old branches; docs and folders tidied; Lumi and Juno stay as they are in the game (Lucas chose option A).
2. Junk sounds by material. Trash piles: six kinds, four sizes, piece by piece (data/trash_piles.json).
3. Landing pod, repair cart and workbench look worn and real. Skip tutorial in the pause menu.
4. Title, settings, profiles and Locker polish. All six languages complete.
5. Planting (Seedling) and watering (Drip) robots, unlocked by research; Multibots do all four jobs.
6. Planet 1 ending: film, numbers, credits, next-planet card, free play.
7. Workbench x1 / x10 / Max, pinned goal on the HUD, Bot Bay Crew page, clearer map icons.
8. Ten litter models from the art branch approved and merged.
9. Title screen walks pass with a mouse and with a controller, new game included.

**Queue, ranked by what a player notices**
1. Frame rate: busy streets with piles run at about 20 to 45 FPS at 1080p on the M5 (measured while other work was running). Target 60. Draw calls reach 3,300 and 22 million triangles in the worst view seen.
2. First launch freezes on the loading screen while shaders compile (helper running).
3. New litter models in the street and piles (helper running).
4. Later-game audit (helper running), then its fixes.
5. macOS build, Steam screenshot list, check walks. No publishing without Lucas.

**UNTESTED:** a real save played to 15% and through the ending; buying planting robots after real research; controller play of the Crew page; how the new sounds sound to a person.

**Small leftovers:** Ochre lines that say "Dig" (data/planets.json 697 and 721); "Warming up 100%" while the loader fades; dormant digging code; docs/ADJUSTING.md cites a muted sound.

Older open items: docs/archive/TASKS_2026-12-16.md. Base tag: `before-big-push`.
