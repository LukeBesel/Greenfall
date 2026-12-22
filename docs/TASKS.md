# Lead board (22 Dec 2026)

**NEEDS FROM LUCAS**
- Nothing right now.

**Before the game is sold on Steam**
- Seven songs were made on Suno's free plan, which does not allow commercial use (audio/songs/README.md, docs/steam/music_rights.json). Lucas, 22 Dec: keep using them for now. Before the game is sold: remake them on a paid plan, replace them, or launch with only our own 11 songs.
- Two Steam accounts on one computer share the same save folder, so their saves can end up in each other's cloud (steam/steam_cloud.gd has no owner check; study: branch fable/verdance-F161-4f5366d, docs/fable/F164.md). Give each account its own save folder when the Steam extension goes in. Nobody can hit this today: the game ships without Steam.

**In progress:** launch push with helpers, each on its own files.

**Exact next step:** merge the running helpers as they report: first launch of the exported app (systems/shader_preheat.gd), pacing (data prices, docs/PACING.md), art slots 11 to 30 in streets and piles, scrap beetles, painted orders, controls and river loads. Then the full test suite, a new macOS build with a timed first launch, and speed (steady 60 FPS).

**Next feature after first launch, pacing and speed: visions on old TVs** (Lucas, 22 Dec: "Maybe rare tvs give you visions or flashbacks from history of what the planet use to be. not neccessarily human life either")
- Build on what exists: story/tv_broadcast.gd (the rewatchable "Still Broadcasting" set in the yard), data/shards.json, the museum and the Codex. No second system.
- First version, Verdance only: five rare TVs in dirty land and trash piles, seen by a flicker and heard by soft static before they are found. Lumi tunes one in and a vision of about 20 seconds plays: the real place as it was, then the static takes it back. Skippable, rewatchable in the Codex, saved.
- What they show, oldest first, mostly not people: a shallow sea with drifting giants; a forest of tree-high ferns and herds; the first birds over the river; the Settlers' town on a summer evening; the last rocket leaving and the first litter blowing in. They must agree with docs/STORY_VERDANCE.md (the Settlers left 300 years ago; miners dug the world up).
- Rare means one every 25 minutes or so on the way to the ending, never needed for progress. The set model comes from Codex's CRT monitor when it lands.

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
10. New litter models in the streets and piles.
11. Opening film: the grey fog over the space scenes is gone. Shaded streets are readable at every hour.
12. Survey globe, Robot Command, garden, Codex and notices read clearly; dead-end studies and pages hidden.
13. Pacing: longest wait for a typical player about 6 minutes in the model (docs/PACING.md). Requests cannot pay a jackpot.
14. First start compiles shaders without long freezes. High runs at 50 to 60 FPS at 1080p on the M5 (docs/PERFORMANCE.md).

**Queue, ranked by what a player notices**
1. A full playthrough from a new save to free play after the ending (helper running).
2. Steady 60 FPS, also beside the biggest pile (helper running).
3. Scripted walks: real bugs apart from stale checks (helper running).
4. macOS build, Steam screenshot list. No publishing without Lucas.
5. Redo ui/pictures/ending_before.jpg with the new litter and light.

**UNTESTED:** a real save played to 15% and through the ending; Ultra preset and Windows speed; a first start on a Mac that never ran the game; buying planting robots after real research; controller play of the Crew page; how the new sounds sound to a person.

**Small leftovers:** Ochre lines that say "Dig" (data/planets.json 697 and 721); "Warming up 100%" while the loader fades; dormant digging code; docs/ADJUSTING.md cites a muted sound.

Older open items: docs/archive/TASKS_2026-12-16.md. Base tag: `before-big-push`.
