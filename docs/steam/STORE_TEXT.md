# Steam store text (draft)

**Draft, 22 December 2026.** Checked against `team/lead` at 1efa6b15. Nothing here has been entered in Steamworks. Lucas approves the wording before anyone does.

The page describes Verdance only, because that is the planet being finished. See [Before this goes live](#before-this-goes-live) for what is still open.

## Short description

Plain text. The Steam field takes about 300 characters.

```text
Lumi, a small rusty robot, has crash-landed in a city buried in trash. Clear the streets by hand, build a robot crew to share the work, and watch grass, animals and lamplight return. Wake six old bases, rebuild a rocket and find out what happened to the planet Verdance.
```

## About this game

Steam formatting, ready to paste.

```text
Three hundred years ago, the people of Verdance left. Their trash stayed.

Lumi kept the last plants alive aboard their ship, the Cradle, until a meteor storm hit and his escape pod came down in the middle of an old river city. The streets are full of tires, dead fridges and burst garbage bags. There is a broken workbench, a trash bin that still runs, and a lot of cleaning to do.

[h2]Start with one street[/h2]
Pull trash into Lumi's chest, haul it to the bin and turn it into cubes, the blocks everything else is built from. Press a tight bale and it is worth more. Spend the cubes on a bigger chest, a wider scoop and enough lift to move the heavy stuff.

[h2]Then get some help[/h2]
Your first robot is a Scoopie. It picks up trash and leaves bales behind, so before long you will want a Haul Bug to carry them. Later come Skimmers that net trash off the lakes, robots that plant and water, and Multibots that switch jobs when you ask. Give orders from above in Robot Command, or let the crew find its own work while you explore.

[h2]Watch the place recover[/h2]
Clean ground turns green on its own. Finish a whole block and its roads, windows and roofs are repaired too. Rabbits, foxes, herons and fireflies move back in. The stray cats never left, and yes, you can pet them.

[h2]Find a way off the ground[/h2]
Repair the bridge over the Wend and walk out to the next town. Each of the six main bases has a landmark to wake, from a windpump to a fairground wheel, and most of them hold a part your rocket needs. The crews you leave behind keep cleaning after you fly on.

[h2]Look under the junk[/h2]
Someone named Nell Hollis left six things behind. Old TVs still pick up pictures of Verdance from long before the trash. There are CDs for your music player, letters, odd little scenes in odd places, and new looks for Lumi and his lantern-bot friend, Juno.
```

## Feature list

Goes under the text above.

```text
[h2]Features[/h2]
[list]
[*]Hands-on cleaning in third person, with upgrades for Lumi's reach, strength, speed and chest
[*]Seven kinds of robot to build, upgrade and assign
[*]Six main bases to wake, each with its own landmark
[*]A research tree that opens new tools and robots
[*]Streets, plants and wildlife that recover as you clean
[*]Hidden keepsakes, music CDs and visions of the old world
[*]Photo mode with a free camera and filters
[*]Larger text, colorblind modes, reduced motion, subtitle options and remappable controls
[/list]
```

## Tags

In order of weight. Steam uses up to 20, and the first five matter most. All of them are existing Steam tags.

1. Cleaning
2. Automation
3. Incremental
4. Robots
5. Cozy
6. Base Building
7. Exploration
8. Third Person
9. Relaxing
10. Nature
11. Resource Management
12. Post-apocalyptic
13. Sci-fi
14. Atmospheric
15. Simulation
16. Casual
17. Singleplayer
18. 3D
19. Wholesome
20. Indie

Left out on purpose: **Idler**, because nothing is earned while the game is closed. **City Builder**, because the city repairs itself. **Farming Sim**, because the player does not farm. **Open World**, because it sets the wrong expectation for a game with a guided route.

## System requirements (provisional)

**Do not publish these yet.** They come from the targets in [PERFORMANCE.md](../PERFORMANCE.md), Godot's published requirements and two computers. No computer at the Windows minimum or recommended level has been tested.

### Windows

| | Minimum | Recommended |
|---|---|---|
| OS | Windows 10 64-bit | Windows 11 64-bit |
| Processor | 4-core x86-64 with SSE4.2 | 6-core x86-64 |
| Memory | 16 GB RAM | 16 GB RAM |
| Graphics | GeForce GTX 1060 or Radeon RX 580, Vulkan 1.2 | GeForce RTX 2060 or Radeon RX 6600 |
| Storage | 3 GB | 3 GB, SSD |
| Notes | Aim: 1080p, Medium, 60 FPS | Aim: 1080p, High, 60 FPS |

### macOS

| | Minimum | Recommended |
|---|---|---|
| OS | macOS 13 | macOS 14 or later |
| Processor | Apple M1 | Apple M5 |
| Memory | 16 GB | 16 GB |
| Storage | 3 GB | 3 GB |
| Notes | Aim: Medium, 30 FPS. Untested | High at 1080p ran at 50 to 60 FPS |

### What the numbers rest on

- **Windows laptop with built-in Intel graphics** (Core 7 150U, 16 GB): 8 to 13 FPS on High and 13 to 17 on Low at 1280x720, up to 8 GB of memory used, 406 seconds for the first load. This was build c57056c3, from source. See the [playtest report](../PLAYTEST_REPORT.md). Newer builds load differently and start such laptops on Low, so it has to be measured again.
- Built-in graphics are therefore below the minimum for now. If the new measurement reaches a steady 30 FPS on Low, lower the graphics and memory lines.
- **M5 Mac:** 50 to 60 FPS on High at 1080p, from [TASKS.md](../TASKS.md). The M1 line is a target only. Intel Macs are left out until one is tested.
- **Storage** is an estimate. The 15 December downloads were about 550 MB zipped, and a lot of art has been added since.
- **Linux and Steam Deck** builds exist, but no one has recorded playing one. Leave both off the page until someone has.

## Store settings

| Setting | Use now | Why |
|---|---|---|
| Single-player | Yes | |
| Controller support | Wait | A scripted walk covers every screen with a controller. A person still has to play with one |
| Steam Achievements, Steam Cloud | Wait | The code is ready, but the Steam extension is not installed |
| English | Interface and subtitles | There is no spoken dialogue to list as full audio |
| German, French, Spanish, Brazilian Portuguese, Japanese, Simplified Chinese | Wait | Complete machine drafts that no native speaker has reviewed |

## AI disclosure

Steam's content survey asks about AI-made content that ships with the game, including art, sound, story and translation. The answer appears on the store page. The repo shows AI was used, so the survey has to say so. Lucas should correct this draft before it is submitted:

```text
AI tools were used while making Greenfall. Some music tracks and the in-game CD cover art were generated with AI. AI assistants also helped with code, 3D models, writing and translation. Nothing is generated by AI while you play.
```

Sources: [songs](../../audio/songs/README.md), [CD covers](../CREDITS.md), [translations](../LOCALIZATION.md), [models](../ASSET_SOURCES.md). If the seven Suno songs are replaced with work made without AI, update the first sentence.

## Before this goes live

1. **Name.** "Greenfall" is one letter away from GreedFall, an existing game series. Get a trademark check before the page is public.
2. **Music.** Seven songs were made on a free Suno plan that does not allow commercial use. Replace or remake them before the game is sold.
3. **System requirements.** Measure an exported build on the Windows laptop again, and on one computer near the minimum.
4. **Other planets.** Ochre, Tidewell, Rime and Anvil can be reached in the current build, but the work now is on Verdance and there is no record of a person playing the others through. If they are finished for launch, add the paragraph below. If they are closed for launch, leave the page as it is.

```text
[h2]Keep going[/h2]
Verdance is the first of five worlds. Ochre, Tidewell, Rime and Anvil each have their own bases, building material and specialist robot. Your crews keep cleaning the planets you leave behind.
```

## Where each claim comes from

"Data" means the content is in the build's files. It does not mean a person has played it.

| Claim | Source |
|---|---|
| Left 300 years ago, the Cradle, meteor storm, escape pod | [STORY_VERDANCE.md](../STORY_VERDANCE.md) |
| Trash to cubes, bales worth more | `data/objectives.json`, `data/currencies.json` |
| Upgrades for Lumi | `data/upgrades.json`. No count on the page, because some belong to later planets |
| Seven kinds of robot | `data/robots.json`: Scoopie, Haul Bug, Parts Finder, Seedling, Drip, Skimmer, Multibot. The other four belong to later planets |
| Research tree | `data/research.json`. No count on the page, because some projects are hidden in play |
| Six main bases, landmarks, rocket parts | `data/planets.json`. Two scripted full runs reached the ending, see [QA_LOG.md](../QA_LOG.md) |
| Blocks repair their roads, windows and roofs | [block_repairs.md](../qa/block_repairs.md) |
| Clean ground turns green on its own | `data/plants.json` |
| Animals, petting cats | `data/fauna.json`, `fauna/fauna.gd` |
| The bridge over the Wend | [BELLFORD.md](../BELLFORD.md), passed a scripted walk |
| Nell Hollis's six things, CDs | `data/treasures.json` |
| Visions on old TVs | `data/visions.json`, added 22 December |
| Looks for Lumi and Juno | `data/designs.json`, `data/glim.json` |
| Photo mode | `ui/photo_mode.gd`, `ui/photo_filters.gd` |
| Accessibility options | `autoload/Settings.gd`, `ui/settings_panel.gd` |
| Crews work while you are elsewhere, not while the game is closed | `systems/remote_progress.gd`, `autoload/SaveManager.gd` |

Steam's own rules used here: [descriptions](https://partner.steamgames.com/doc/store/page/description), [tags](https://partner.steamgames.com/doc/store/tags), [content survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey). Engine needs: [Godot system requirements](https://docs.godotengine.org/en/stable/about/system_requirements.html).
