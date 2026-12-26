# How players find the seven extra crews

**A main-route player got no invitation to a favour at any of the seven sleeping bases.** The rocket already lists the places. The favour hints all need a crew that's awake. Juno now links the two once on Verdance, once on Rime and once on Anvil.

Source audit at `2b18a3d71`, using the order and site numbers in [After the story](after_story_map.md). Times below are code intervals in seconds of play. This is a source check, without a timed playthrough.

## What the rocket already says

These are the exact English offers while the base sleeps. They return each time Lumi opens the local destination list, except for the pad he's standing on. The order numbers below follow the route. The picker can sort the actual rows by distance.

| World | Order / site | Name on the flight list | Offer | Favour after waking |
| --- | --- | --- | --- | --- |
| Verdance | 7 / 5 | Bus Depot | The last bus never left. Switch its lights back on. | The last bus |
| Verdance | 8 / 1 | Crane Court | Restart the crane that built this skyline. | The kite in the branches |
| Verdance | 9 / 3 | Tank Hill | Repair the tank that fed the hillside gardens. | The dry tap |
| Verdance | 10 / 6 | Lake Light | Light the beacon that guided the night ferries. | The low roof |
| Rime | 13 / 9 | Cold Store | Sheds cut into the ice, where the camp kept a winter of food. | Flour under a leaky roof |
| Rime | 14 / 10 | Mess Hall | The long hut where every shift ate together. The kettle is still on the stove. | The night shift’s supper |
| Anvil | 20 / 8 | Old Smelt | A fallen smelter hall, with vines already on the frame. | A vine cutting |

`HubPlan.listed` opens all extras after 6, 11 and 19 main bases respectively, including home. A previous visit can keep a base listed earlier. `OrbitSites.destinations` and `destination_offer` use the hub description on each of these seven rows. `RocketPicker` shows it under the name. `HubPurpose.status_text` can add “New” or the next piece of work. A new pad at capacity says “Upgrade the rocket first”. Mk I holds 3, Mk II holds 5, Mk III and IV hold 99 each. The ordinary main routes already take Lumi past Mk II.

## Who else tells him and when

| Source | What a player hears or reads | Frequency and limit |
| --- | --- | --- |
| `story/free_play.gd` and `systems/glim/glim_guide.gd` | “Or first start a crew at %s. The rocket goes there.” Juno can say “We could fly to %s and start a crew there.” | The card can keep suggesting the next town during the drive goal. Juno's separate `return_yard` invitation is saved once per world, subject to the return goal, capacity, local pad and unblocked destination. Both explain crews. |
| `data/planets/verdance/marks.json` and `CleanMarks._moments` | “Bus Depot  ·  Look for flowers on a bench.” The other three use the same ending. | 35%, 40%, 45% and 50% in table order. At most one distant call per waiting mark, with 240 seconds between calls. Visiting first or loading past the mark can remove the need. |
| Rime's `route.json`, `marks.json` and `treasures.json` | “Five are left on the rocket's list. The Mess Hall is the one with the soup.” At 85% “The snow at the Mess Hall smells of soup.” The two keepsake hints say “Under the trash at Cold Store.” and “Under the trash at Mess Hall.” | A goal reason, a possible one-time kettle call and hints on demand. They concern bases, food and finds. Old Smelt's “Under the trash at Old Smelt.” likewise points to the Hard Hat. |
| `story/asides.gd` | “Optional: A favour for the crew at %s” | A distant suggestion can show for 20 seconds, with 600 seconds between starts. It competes with other suggestions on eligible clean cards. The distant search skips sleeping hosts. Local activities also require an awake base. |
| Verdance `favours/favours.gd` | “A note by the orange flag” and a bearing | Once per quiet visit within 55 m of a placed note, or the current direction for a started job. The host requires a woken yard. |
| Rime `fun/favours.gd` | “A note from the crew. Look for the red pennant.” or “The crew at %s left a note on a red pennant.” | After the story. The local line takes 3 eligible seconds, once per key on the loaded piece. The next-note hint takes 6, once until another finish or reload. It chooses only woken crews. |
| Anvil `fun/favours.gd` and `favour_words.gd` | “The crew at %s left a note under a striped flag.” | After the home light, at least 75 eligible seconds of quiet and 12 settled at a base. One saved call per awake crew before starting. Another call waits 360 seconds. |
| `ui/favour_guide.gd`, `goals_page.gd`, `codex_screen.gd` | “Favours in progress” and “Finished favours” | On demand. These use started and completed records. “Small Favours” explains that a job can wait but names no sleeping host. |

## The new invitation

| World | Main bases only, in English | Earliest opportunity |
| --- | --- | --- |
| Verdance | Up for a favour? Wake Bus Depot and Crane Court. The crews at Tank Hill and Lake Light need a hand too. | After the onward ending finishes, or the earlier closing ending has been seen. The objective chain ends at base four. It cannot serve as the only test. A partly watched ending still takes priority. |
| Rime | Up for a favour? Wake Cold Store and Mess Hall. | After the story through `rime_exit` and `StoryArc.given`, which also recognises restored older saves. |
| Anvil | Up for a favour? Wake Old Smelt. | After the story through `anvil_light_on` with `anvil_light_lit` recorded, matching the crew's own test. |

The cue needs a nonempty completed story chain, every main base awake and room for another base. A visited but sleeping site stays in. Waking a site removes its name immediately. A finished favour also rules it out if the wake record went missing. With no sleepers there is no line. It changes no goal, fare, route, choice of pad or reward.

`data/glim_extras.json` pairs each hub id with its favour record. The names come from `HubPlan.hub_name` in base order. `systems/glim/extra_bases.gd` reads the current world only. The small hook in `WindDown.offer` is necessary because `data/glim.json` has no story cue reader and `GlimGuide.next_cue` returns early on an empty card. A fresh instruction, chapter, visiting job, ready restoration or credits suggestion keeps its turn. The same priority check applies to #641's `landing/bin` and `landing/bench`. The call to `WindDown.offer` follows `next_cue` in both revisions. This change leaves that caller untouched.

`GlimGuide.tick` waits for Juno, the subtitle bar, WREN, screens, tutorial and card. The invitation also yields to a pending Homeward scene, a surprise, film, race, result or active conversation. Its 15-second settling time takes 43 eligible checks of 0.35 seconds. A blocked check can delay it. The cue is rebuilt on each check. Only queuing it sets `flags.glim_guide["extra_bases/<planet>"]`, once even if the bar splits the sentence. This is the normal per-world guide history saved by `GameState.to_dict` and restored by `from_dict`. An unqueued suggestion can return after loading. An already queued one stays spent.

## Checks

The table gives the longest subtitle chunk over every nonempty subset of sleeping hosts. I substituted the seven actual catalogue names and applied the sentence boundaries and 80 or 30 character caps in `Subtitles.chunks`. There are 19 subsets per language, 133 cases in all. No name splits and no cue needs more than two chunks. These are character counts before screen layout.

| World | EN | DE | ES | FR | JA | PT-BR | ZH-CN |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Verdance | 64 | 54 | 72 | 69 | 30 | 68 | 29 |
| Rime | 47 | 52 | 53 | 58 | 23 | 54 | 15 |
| Anvil | 32 | 49 | 51 | 52 | 20 | 47 | 14 |

`tests/test_extra_bases_told.gd` exercises the real guide queue and the spoken key across JSON reload, every host subset, story and rocket gates, fresh instructions, replay priority and the two unaffected planets. Run it with `test_wind_down.gd` and `test_glim_guide.gd`. For the screen check, finish each story with just the main route awake, let the bar clear, then save and continue. Verify the full place names at maximum text size and silence on the second visit.
