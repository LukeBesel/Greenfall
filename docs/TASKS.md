# Lead board (22 Dec 2026)

**NEEDS FROM LUCAS**
- Nothing right now.

**Before the game is sold on Steam**
- The name: "Greenfall" is one letter away from the game series GreedFall. Get a trademark check before the store page is public.
- Store text, tags and system requirements are drafted in docs/steam/STORE_TEXT.md. Lucas approves the wording and corrects the AI disclosure. System requirements wait for the laptop's new numbers.
- Seven songs were made on Suno's free plan, which does not allow commercial use (audio/songs/README.md, docs/steam/music_rights.json). Lucas, 22 Dec: keep using them for now. Before the game is sold: remake them on a paid plan, replace them, or launch with only our own 11 songs.
- Two Steam accounts on one computer share the same save folder, so their saves can end up in each other's cloud (steam/steam_cloud.gd has no owner check; study: branch fable/verdance-F161-4f5366d, docs/fable/F164.md). Give each account its own save folder when the Steam extension goes in. Nobody can hit this today: the game ships without Steam.

**Launch target:** an ordinary Windows laptop with built-in graphics must run this game (docs/PLAYTEST_REPORT.md). Lucas, 22 Dec: load and speed at least 50% better, ahead of new content.
| What | Before | Now | Measured |
|---|---|---|---|
| First launch, waiting in all | 303 s | 82 s | exported Mac app, 1080p High |
| Start to first picture | 7.3 s | 0.3 s | this Mac |
| Later launch, title + New Game | 20 s | 17 s | exported Mac app: NOT there yet |
| Low, processor slowed four times | 19 FPS | 40 FPS | this Mac, a simulation |
| Windows laptop | High 8 to 13, Low 13 to 17 FPS, 67 to 78 s blank | UNTESTED on the new build | team/playtest |

**In progress, each on its own files:** later launches and long frames; Low preset with less on screen; memory; Codex's helpers 41 to 45; workbench, Bot Bay, then incinerator, charger and signal tower (slots 46 to 50). In the cloud: leftovers, translations, Steam text, film review, code review, QA.

**Exact next step:** review and commit the slices the helpers hand over, then export the Mac app with packed shaders (tools/pack_shader_cache.sh), time it again and take the Steam pictures (docs/steam/SCREENSHOTS.md).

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

15. Five rare TVs show visions of the planet's past (story/vision_*.gd, data/visions.json).
16. About 100 recorded sounds; burning meteors in the film; controller-only play through nearly every screen by script.
17. Codex's junk (21 to 36), beetle, Scoopie and Haul Bug in the game. Slots 1 to 51 approved.
18. A find halfway through the west bank; the Depot costs less and is offered sooner.
19. First picture at once, quick exit, first launch 73% shorter, half the physics ticks on slow computers.

**Queue, ranked by what a player notices**
1. Later launches in half the time.
2. The Windows laptop on the new build, then whatever it shows.
3. Minutes 43 to 57 replayed with the cheaper Depot; money after the ending; a beat between base 6 and the ending (QA requests 11 to 14).
4. macOS build, Steam screenshot list. No publishing without Lucas.
5. Redo ui/pictures/ending_before.png with the new litter and light.

**UNTESTED:** a real save played to 15% and through the ending; Ultra preset and Windows speed; a first start on a Mac that never ran the game; buying planting robots after real research; controller play of the Crew page; how the new sounds sound to a person.

**Small leftovers:** Ochre lines that say "Dig" (data/planets.json 697 and 721); "Warming up 100%" while the loader fades; dormant digging code; docs/ADJUSTING.md cites a muted sound.

Older open items: docs/archive/TASKS_2026-12-16.md. Base tag: `before-big-push`.
