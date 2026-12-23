# Lead board (23 Dec 2026)

**NEEDS FROM LUCAS**
- Nothing right now.

**Before the game is sold on Steam**
- The name: "Greenfall" is one letter away from the game series GreedFall. Get a trademark check before the store page is public.
- Store text, tags and system requirements are drafted in docs/steam/STORE_TEXT.md. Lucas approves the wording and corrects the AI disclosure. System requirements wait for the laptop's new numbers.
- Seven songs were made on Suno's free plan, which does not allow commercial use (audio/songs/README.md, docs/steam/music_rights.json). Lucas, 22 Dec: keep using them for now. Before the game is sold: remake them on a paid plan, replace them, or launch with only our own 11 songs.
- Two Steam accounts on one computer share the same save folder, so their saves can end up in each other's cloud (steam/steam_cloud.gd has no owner check; study: branch fable/verdance-F161-4f5366d, docs/fable/F164.md). Give each account its own save folder when the Steam extension goes in. Nobody can hit this today: the game ships without Steam.

**Launch target:** an ordinary Windows laptop with built-in graphics must run this game. Lucas, 22 Dec: a working, playable game first; load and speed at least 50% better.
| What | Before | Now | Measured |
|---|---|---|---|
| First launch, waiting in all | 303 s | about 66 to 75 s | exported Mac app, 1080p High, busy Mac |
| Start to first picture | 7.3 s | 0.3 s here, 3 s on the laptop | |
| Later launch, New Game on High | 20 s with the title | 7.9 s without the title (aim 7) | this Mac |
| First robot rolls out | stop of 0.4 to 0.7 s | under 0.03 s | this Mac, Vulkan Low |
| Windows laptop, title / New Game | 95 s from source | 35 to 39 s / 35 to 47 s, real build | docs/PLAYTEST_REPORT.md |
| Windows laptop, Low | 13 to 17 FPS | 18 to 22 FPS, NOT there yet | before the 75% picture size for built-in graphics |
| Intel MacBook, Low | | 24 FPS; the processor is the limit | older version |

**Who does what now**
- Lead (this Mac): merging in batches, Planet 1, builds.
- Windows laptop (Dell): docs/PLAYTEST_TASKS.md, building and testing.
- Intel MacBooks: the graphics hang (**open launch blocker**; PRs 180, 258 and 269) and long runs.
- Cloud threads: planets 2 to 5, their texts, looks, bug hunt, the whole-game play, QA.

**State on 23 December, 20:00 UTC: this account may stop until 29 December, 19:00 UTC (weekly limit).** The Dell uses another account and goes on.
- `team/lead` holds everything up to batch twenty-three: flashback TVs, more Tidewell chapters, better texts in all languages, looks rounds one and two, the short ending.
- Lucas's Mac app and the Windows zip are d2e6d8aca (batch twenty-three). Two true first starts on a busy Mac: 69 and 65 s, longest stop 1.2 s, no errors. The Windows zip was never started.
- **The loading screen stays as it is** (Lucas, 23 Dec: "I liked how it has been"). `team/screens` changes its bar and words: take `ui/loading_screen.gd` from team/lead when that branch is merged.
- Ready to test: `team/looks-three` (Verdance: soft shade under street furniture on Low, fuller tubs, no pot on a road that is still being built).
- Work of this Mac's helpers, saved when the account ran out. What is proven and what is not stands in each commit's text. Nearly finished, best first:
  `team/wip-trash-piles` (faded, dusty pieces, nothing hangs in the air), `team/wip-robot-ways` (robots no longer stuck on Rime's snow; measure Anvil and Verdance again),
  `team/wip-first-arrival` (first minutes on planets 2 to 5), `team/wip-late-verdance` (25% film, Locker sign, ending), `team/wip-base-round-three` (Ochre and Tidewell bases).
  Half done: `team/wip-fireflies`, `team/wip-ground` (`tools/h2_*` are trials to delete), `team/wip-hitches` (delete `h7_old_procmesh.gd`).

**Exact next step:** finish the play-throughs of batch twenty-three that were still running (the other Planet 1 groups, planet_music, walk_museum) and fix what fails. Then looks-three, then the wip branches one at a time: read, finish, test, look at pictures, merge. After that `team/screens` with the point above, PRs 269 and 274 (first start; one old Mac got slower with them, so time a true first start), then the frame rate at 1080p in the busiest place.

**A batch, step by step:** merge the ready PRs onto team/lead in a snapshot, import, run the whole unit suite and `tools/check_exit.sh`, look at pictures of what changed, then fast-forward team/lead. Never push main or a claude/ branch: that publishes a release.

**Done on 23 Dec**
1. Limited boost on double-tap W with an upgrade, a faster hover-sled that comes when called, a short key list (left and right click, E, Tab, J, G).
2. Robots start as scrap and look better with every upgrade; one colour a kind from the Locker. Red fire in the trash bin.
3. Shadows no longer jump back and forth: the lights that cast them follow the sky in small steps (planet/sky_director.gd `_aim`).
4. New models for the baler, conveyor, recycler, Locker, Bot Fabricator, generator, lamp and scale. Two shops to walk into. A museum on every planet.
5. Four stops of up to 1.7 s on the first walk are gone. Crews of thousands cost less than half.
6. About 20 bugs from the bug hunt. Shared work for planets 2 to 5, Rime's land and sixteen bases.
7. Every base starts empty after the crash and the player builds all of it. Trash piles are single pieces to pick up. Machines in a yard no longer overlap (`--yard-spots`).
8. Batches 9 to 12: Ochre, Tidewell and Anvil with their own stories and bases, robots that ride to where trash is left, saves that keep going when a story step meets a full planet, less memory near trash piles, lighter graphics on Low.
9. The Light setting starts with 24 worker threads. With fewer, Godot can freeze for good while shaders are built (its fix is #123312).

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
1. The graphics hang on Intel Macs.
2. 30 FPS on Low on the Windows laptop and the Intel MacBooks. On OpenGL a draw call costs four times what it does on Metal: Lumi (94 draws), landing pod (99), hub frame (43), HUD (about 150).
3. FPS fell from 30 to 13 in 40 minutes on an Intel MacBook; find what grows.
4. Freezes of 2 to 5 s there: first conveyor station, first skimmer upgrade, rain starting.
5. Junk far away: 667k triangles, once trash piles are merged.
6. Money after the ending; a beat between base 6 and the ending (QA requests 13 and 14).
7. Two Bot Bays price the same robot equally while both orders wait (fleet.gd `_priced_count`); a landmark takes E while Lumi carries a bale (hub_purpose.gd).
8. "Roll 1 km." and "Roll 10 km." stay English on achievement cards; grass grows in Rime's opened water.

**UNTESTED:** a real save played to 15% and through the ending; the Ultra preset; the newest version on the Intel MacBooks and on Windows; whether 75% picture size helps the laptop; buying planting robots after real research; controller play of the Crew page; how the new sounds sound to a person.

**Small leftovers:** Ochre lines that say "Dig" (data/planets.json 697 and 721); "Warming up 100%" while the loader fades; dormant digging code; docs/ADJUSTING.md cites a muted sound.

Older open items: docs/archive/TASKS_2026-12-16.md. Base tag: `before-big-push`.
