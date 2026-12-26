# What disappears from the radio strip?

**The USB clue needs attention first.** Reading a drive spends the clue and removes the drive. Its song and destination never arrive together. If Lumi already has a map pin, he gets no new marker either. Next, put the new move's controls on each yard game's result, and show the actual prize on the race or master-score result. Keep the strip quiet. Put each correction on the surface the player is already using.

Other losses are narrower. Leaving during a parcel ending can remove its only immediate confirmation. Several pickups lose their item name or exact payment. Three unsuccessful event endings lose the reason for the disappearance. Most scripted endings still have a visible change, dialogue or both.

## What was counted

At `375a65ce95ed`, a source scan of 1,381 game scripts outside add-ons, tests and tools found 316 `EventBus.toast.emit` sites. **48 sites can reach the four permanent filters**, including one direct HUD call. These are send sites. A single site may supply several lines, depend on an unlock, or be dormant in the current game. The tables include those exceptions. This is a source audit. Godot, gameplay and screenshots are **UNTESTED**.

| Route into the filter | Sites |
|---|---:|
| Explicit `reward` | 36 |
| Conditional `reward` | 5 |
| Explicit `low` | 3 |
| Sightings reclassified from `hint` to `low` | 2 |
| Achievement reclassified from `story` | 1 |
| Direct `level` from HUD | 1 |

- `ui/hud.gd:124–127,601–617` calls `Subtitles.cut` before glyph substitution, posting or fallback. A cut never reaches the old stack. `ui/subtitles.gd:139,210–212,861–871,906–914` also checks the four kinds on direct queue entry. The developer counter there misses ordinary HUD rejections.
- The English and translated achievement and sighting prefixes are checked even for `story`, `hint` and `info`. Both prefixes have text before the first placeholder in all six shipping translations. `SaidLately` records speech, with a separate route for banter (`ui/subtitles.gd:791–795`, `story/banter.gd:436`). None of these notices becomes a replayable radio transcript.
- A film or race can hold other notices. Normal queue merging, age limits, crowding and the early hint rule can also cost a line (`ui/subtitles.gd:157–212,237–238,873–902,1060–1062`). Those are separate from the 48. The last section covers early hints. The five variable-kind senders at `planet/orbit/orbit_crews.gd:270`, `planet/planets/ochre/ochre_signs.gd:224`, `planet/planets/rime/fun/piece.gd:208`, `planet/planets/tidewell/fun.gd:375` and `planet/planets/tidewell/lost_run.gd:426` have no extra permanent kinds at their callers.

**Covered** means the player can still get the fact. **Partial** means some information disappears. **Lost** means the communication has no equivalent here. **Dormant** identifies a different mode or unused path. A saved flag alone is never a player-facing substitute.

## Finds and music

| Source | Filtered line | What survives |
|---|---|---|
| `systems/usb_clues.gd:169` | USB clue, song, base, then either follow Juno's pin and clean the hex or your own pin stays | **Lost as a clue.** `remember` stores the ID, sets a pin only in an empty slot and prevents respawn (29–65, 120–133). A sound plays and the drive goes away (156–174). The marker reads “CD” (`story/waypoint.gd:651–657`). A locked disc can show the base under “? ? ?” in `ui/extras_cd_list.gd:38–46,98–110`. It cannot pair it with the title. The earlier pink-glow hint at 112–117 leads only to the drive. |
| `planet/cd_finds.gd:528` | An old or scratched CD lay under the trash | **Covered at pickup.** The starter card has its own path. The first other rubble line is a hint, later ones are cut. Sparkle, detector and the disc remain, then a scratched-disc choice or a normal grant (523–528, 605–637, 117–123). |
| `scenes/slice_orbit.gd:1334` | The radio has moved beside the workbench | **Partial.** The level-two move is physical (1325–1334). The radio settles with dust and sound (`systems/extras/radio.gd:311–315`). Away from the yard, the new location goes unexplained. |
| `systems/extras/radio.gd:349` | New song on the radio, with track title | **Lost.** The chime remains. The check saves 13 possible conditional IDs from `data/radio.json` (45–52, 113–154, 343–350). None of those IDs occurs in `data/songs.json`. The CD page uses `Tunes.listed()` (`ui/extras_cd_list.gd:82–86`). Verify the old catalog still belongs in play before restoring this notice. |
| `ui/extras_cd_list.gd:93` | CD player, shuffle | **Covered.** The active shuffle row and mode are redrawn (84–97, 138–143). These are the Extras controls, distinct from the usual picker (`systems/extras/radio.gd:254–260`). |
| `ui/extras_cd_list.gd:116` | Now playing, title and artist | **Covered.** Title, artist and selected marker on the row, credits in the detail pane (99–117, 138–147). The live HUD title is separate (`ui/now_playing.gd:117–138`). |

## Progress, collection and builds

| Source | Filtered line | What survives |
|---|---|---|
| `ui/hud.gd:127` | Lumi reached level N, plus rewards | **Covered for the latest level.** The hotbar listens independently and draws level, amounts and extras (`ui/hotbar.gd:87,215–225,452–457,516–526`). Several levels at once replace that single display. The separate workbench unlock is `info` (`systems/lumi_level.gd:256–268,312`). |
| `systems/achievements.gd:326` | Achievement name and description | **Covered.** Codex → Achievements, including unlocked details (`ui/codex_screen.gd:1031–1096`). Named notices also skip their chime. More than three on the first scan can produce a separate count (315–328). |
| `systems/achievements.gd:335` | Codex entry name | **Covered.** Entries remain browsable (`ui/codex_screen.gd:623,722`). The first lesson, early suppression and group count have separate rules (305–335). A count for more than two can survive. |
| `fauna/fauna.gd:3490` (queued at 3472) and `planet/planets/tidewell/sea_life.gd:1072` | New sighting, species and Codex direction | **Covered in the Codex.** Both unlock the animal page before sending. Sea life normally delegates to Fauna and uses its own line only as a fallback (1063–1072, `systems/codex.gd:93–97`). The discovery prompt is gone. |
| `systems/collection.gd:56` | New item, name and Codex shortcut | **Covered in Collection.** The item is added first and non-quiet grants sparkle (50–57). Collection rows show ownership and details (`ui/codex_screen.gd:886–895,995–1007`). No shortcut reminder. |
| `scenes/slice_orbit.gd:588` | Paint name and Locker direction | **Partial.** Find sound and, outside reduced motion, a colored sparkle (583–591). The named unlocked swatch is in Lumi's editor (`ui/lumi_builder.gd:704–720`). No new-find direction to the Locker. |
| `scenes/slice_orbit.gd:610` | Milestone, exact number of clean hexes | **Partial.** Fanfare and confetti (603–610). WREN mutes that event (`story/wren.gd:20,54,255`). The threshold uses Lumi's paid-cell set (31, 624–625). The Codex total at `ui/codex_screen.gd:1165` reads a different counter. |
| `plants/hex_levels.gd:419` | Hex level, name and award | **Partial.** The floating label has level and name only (374–390, 407–419). With automatic growth only Clean has a nonempty award in `data/hex_levels.json:20–24`. The wallet changes, the itemized value is absent from that label. |
| `plants/composter.gd:107` | Press level, cycle time and seeds per cycle | **Dormant.** Automatic growth skips press setup (`data/plants.json:3`, `plants/auto_grow.gd:33–45`, `scenes/slice_orbit.gd:961–975`). Manual mode shows level and hopper (157–163). Both rates disappear. |
| `player/patch.gd:1786` | Found part type, rarity and Parts gain | **Partial.** Salvage pays immediately. Parts can fly to the counter and paid legendary finds on Verdance get floating gain text (1735–1737, 1777–1787, `ui/coin_flight.gd:86,200`). No part-type receipt. |
| `story/signal_tower.gd:143` | Signal percentage, newly reached or clearer WREN | **Covered.** Tower rebuild, chime and WREN callback (135–146, `story/wren.gd:237`). The HUD keeps the signal percentage (`ui/hud.gd:719–724`). |
| `systems/research.gd:797` | Research complete, project name | **Covered.** The first uses `goal`. Later projects still chime (795–798). The workbench shows name, effect and researched state (`ui/bench_lists.gd:470–479`). New robot-plan dialogue is separate (778–792). |
| `systems/late/late_works.gd:500` | Project and completed stage | **Partial.** The menu names the next stage, and the purchased stage is saved and filmed (353–386, 480–500). The structure remains. The just-finished stage name can disappear from the menu. |

## Robots

| Source | Filtered line | What survives |
|---|---|---|
| `robots/sphere/sphere_fleet.gd:169` | Ready in one minute, keep cleaning | **Covered.** The bay flashes, the workbench gives build time, a countdown and release action (`ui/bench_bots.gd:353–373`). For an order on the objective card, `story/objectives.gd:1772–1784` also says to keep cleaning. |
| `robots/sphere/sphere_fleet.gd:323` | Model and name built, plus cleanup duty for cleaners | **Covered.** Only builds after the first use `reward`. The robot spawns and greets Lumi (306–323). The crew card shows its name, model and job (`ui/crew_board.gd:210–224`). |
| `robots/fleet.gd:216` | Model, name, cleanup duty and possible quirk | **Dormant in globe play.** This is the base implementation. `planet/orbit/orbit_crews.gd:364–365` constructs SphereFleet, whose build override begins at line 281. Do not count both announcements on one hire. |
| `robots/sphere/sphere_crew.gd:2591` | Named robot is free and back to work | **Partial.** At four metres the rescue clears and the robot can take work again. The Help marker vanishes (`robots/sphere/command_overlay.gd:879–880`). The same marker can disappear on timeout or distance (2580–2592). Only the lost line distinguishes a successful visit by name. |

## Games and races

The yard board advertises `unlock` before a win and then switches to score targets (`planet/games/yard_games.gd:258–269`). The result uses that short field too (343–355). It does not present the longer `told` instruction. These are the words on this revision, before any proposed copy changes.

| Source | Filtered line | What survives |
|---|---|---|
| `planet/games/yard_games.gd:364`, `data/yard_games.json:18–19` | Trash Toss, hold the drop control to aim from the chest, throw and use the bin | **Partial.** “Throwing trash anywhere” survives. The chest mechanic requires an empty hand, a nonempty chest and the perk. Hold to aim and release to throw (`planet/games/free_throw.gd:36–45,63–73`). The result omits these controls. |
| Same sender, `data/yard_games.json:42–43` | Can Alley, throws go almost half as far again | **Partial.** “Strong arm: throws go farther” survives. The size of the change is lost. Speed rises by a factor of 1.2 (`planet/games/free_throw.gd:10,84`). |
| Same sender, `data/yard_games.json:62–63` | Beetle Bop, press jump again in the air and hold | **Partial.** “Gliding after a hop” survives. The second press and hold matter (`player/patch.gd:855`, `planet/sphere/sphere_motor.gd:347–351`). |
| `planet/games/yard_games.gd:382` | You won Bucket, Propeller cap or Beetle feelers | **Partial.** The Locker shows the earned head option (`ui/lumi_builder.gd:806–815`, `data/style_parts.json:292–320`). A first win at master score still displays the perk, otherwise the result just says “Master score!” (343–368). Neither names the hat. |
| `planet/races/races.gd:828` | You won a named hat, CD or number of Parts | **Partial.** The board previews a prize until it has a best time (290–296, 386). The result shows the race margin (701–725). Hats go to the Locker. Eligible secret CDs can get a separate story discovery (`systems/tunes.gd:413–423`). The actual Parts award has no result line, including the substitute for an already-owned CD (812–828). |

First-win race amounts at `data/races.json:9–20` make the gap concrete. Flag Hunt pays 40 Parts, Ring Road 120, Lost Buoys 150, Frost Flags 200 and Double Shift 400. On an already-owned disc, Sandstorm Run substitutes 200 and Grand Regatta 400. Town Dash, Dune Slalom, Stone Arch Run, Ice Ring and Night Express award the Straw hat, Racing goggles, Captain's cap, Bobble hat and Hard hat respectively.

## World events

`systems/events.gd:415` routes **all nonempty endings** below to `reward`, including failures. The HUD banner tracks only the active event (`ui/event_hud.gd:343–356`). On success, `_pay` assembles the same award string for floating text and plays a coin sound (`systems/events.gd:671–704`). That label is transient, can overlap another pickup and is not a history (`art/vfx.gd:295–319`). The `event_won` call at line 413 does not restore an explanation. WREN rejects ordinary event triggers (`story/wren.gd:255`).

| Call in `systems/events.gd` | Ending removed | What survives |
|---|---|---|
| 859 | Supply crate opened, plus award | **Covered at the crate.** Contents float at the pickup. |
| 861 | Beacon timed out, drone took it back, another will come | **Lost.** The crate and active banner disappear. No reason or reassurance. |
| 948 | Rain moved on, plus what washed up | **Covered at Lumi.** The same amounts float at his position (947). |
| 1071, 1102 | Named robot recovered on its own and looks embarrassed | **Lost.** The interruption ends. The name, independent recovery and joke disappear. |
| 1112, 1124 | Named robot fixed and working again, plus award | **Partial.** Work can resume and the payment floats. The named confirmation is gone. |
| 1246 | Visitor wandered off and will return somewhere green | **Lost.** The player loses the habitat clue as well as the return promise. |
| 1276 | First photo in Collection or another shot of the species, plus award | **Partial.** Flash, shutter, ding and award at the animal. The first photo is recorded in Collection (1266–1276). No immediate first-versus-repeat explanation. |

## Planet jobs

Paths in the next three tables start at `planet/planets/<planet>/`. The radio drops these as `reward`. Film lines and WREN dialogue are separate. WREN's optional comments below require him to be awake. A fanfare confirms a change but cannot identify an amount or place.

### Ochre

| Source | Missing words | What survives |
|---|---|---|
| `ochre_lamp_line.gd:285` | Road lit, with the names of both bases | **Partial.** The bulbs and fanfare identify the completed stretch (274–286). The two-name announcement is gone. |
| `ochre_lamp_switch.gd:80` | “Sam's lamp line is whole.” | **Covered.** The film, line glow and beams already show the finished line (69–81). |
| `ochre_last_haul.gd:634` | “Load 42: delivered.” | **Covered.** The garden film and WREN lines finish the haul, followed by a fanfare (623–646). |
| `ochre_signs.gd:266` | “The joke was true: water, right by the road.” | **Covered.** The tap runs when built. A coin receipt and flight show the pay, and the separate comment about drivers laughing can play (215–224, 253–267). |
| `moments/ochre_moment.gd:202` | Six different endings below | **Covered.** Only the final part sends the notice. Every part sparkles and the last gets a fanfare (190–204). |

The six callers of `did_part` live under `moments/`. None needs a second completion message.

| Source | Final line | Visible or spoken confirmation |
|---|---|---|
| `ochre_moment_bells.gd:737` | “Six glass bells hang in the wind.” | The last bell rings. WREN can count the six and suggest swapping one (731–742). |
| `ochre_moment_camps.gd:250` | “All five camps of B shift work again.” | The lantern and prompts change. WREN can count the five camps (247–256). |
| `ochre_moment_gates.gd:273` | “The gardens are green again.” | A filled garden changes the trees. The last calls out six wet gardens (269–277). |
| `ochre_moment_mirrors.gd:486` | “Sam's light line shines again.” | The last row closes and offers the wheel (482–491). |
| `ochre_moment_organ.gd:527` | “The wind organ plays again.” | The finished instrument and a comment about the whole song (526–531). |
| `ochre_moment_photos.gd:371` | “Sam's photographs hang at the truck stop.” | The board fills and straightens, with a possible comment about the paired pictures (369–377). |

### Tidewell

| Source | Missing words | What survives |
|---|---|---|
| `harbour_answer.gd:86` | “The harbour radio has its answer. Tidewell's story is complete.” | **Partial.** The film shows the signal passing from island to island and sets `tw_harbour_answered` (73–87). The spoken ending says the sea can wait. Only the cut line explicitly declares the story complete. See `data/planets/tidewell/story.json:146–151`. |
| `sea_lines.gd:44` | “Tidewell is clean. The tide comes in clear and the reef is lit.” | **Covered.** Restoration, a separate condition from answering the harbour, triggers three lines about clear water and 41 lights when WREN is awake and the scene is free (23–44, `data/planets/tidewell/story.json:26–31`). |

### Anvil

`engine_nine.gd` uses `nine_words.gd:84–107` and `night_shift.gd` uses `night_words.gd:110–121`. Their optional follow-up comments run through `engine_nine.gd:1620–1627` and `night_shift.gd:1366–1373`.

| Source | Missing words | What survives |
|---|---|---|
| `engine_nine.gd:1115` | “All three bays are full.” | **Covered.** The loader sets the pots. WREN can wonder what will grow (1106–1116). |
| `engine_nine.gd:1153` | “The water wagon is full.” | **Covered.** Rising level, returning crane, gate change, ding and a possible “Full” from WREN (1143–1154). |
| `engine_nine.gd:1173` | “Delivered” with soil, water, saplings, glass or pots | **Partial.** The wagon comes off, the garden changes, a chime plays and the count advances. WREN comments on the first and fifth. The individual cargo receipt is gone (1167–1180). |
| `engine_nine.gd:1245` | “The rails are clear.” | **Covered.** Pipe moves, chain disappears, gate opens, thud and dust (1236–1245). |
| `engine_nine.gd:1681` | “Engine Nine: every wagon delivered.” | **Covered.** Final garden shots, lit lanterns, closing lines and fanfare (1665–1683). |
| `night_shift.gd:730` | “The substation hums again.” | **Covered.** The last fuse sparks, changes the scene and earns a ding. WREN can mention the hum (724–732). |
| `night_shift.gd:842` | The canteen street, brick houses or dance hall have their cable | **Covered.** The hook sparkles and the cable stays. WREN can comment on each. The junction instruction on line 3 uses `info` and passes the filter (838–844). |
| `night_shift.gd:1281` | “The canteen street runs.” or “The whole Row runs.” | **Covered.** Completed switchboard, player stands up, fanfare, changed scene and possible comment (1276–1283). |
| `night_shift.gd:1419` | “Furnace Row has light at night.” | **Covered.** The film and live lights show it. The end gets a fanfare (1411–1421). |
| `home_light.gd:525` | “The home light is lit.” (`light_words.gd:30`) | **Covered.** The film ends and the mast lights at full power (516–525). |
| `ball_run.gd:755` | “All eight notes. The ball run plays its tune again.” plus money and Parts | **Partial.** The parade, notes, fanfare and WREN comment confirm success (741–776). The receipt is lost. The base grant is 1,500 before scaling and 15 Parts subject to the once-only payment (`ball_run.gd:27`, `planet/sites/hub_plan.gd:472–493`). Do not quote the raw grant as the amount received. |

### Interplanetary parcels

`story/parcels/work.gd:139–157,178–203` pays Parts and records completion before checking whether Lumi stayed. Both paths discard the same `done` text. **Covered on site** by the final camera move, the parcel's own `last` lines and fanfare around `story/parcels/work.gd:201`. **Lost on departure** at `story/parcels/work.gd:155`. Leaving before the shot skips all three, so the player gets no immediate local confirmation from this path. The result and balance persist. Neither text names the Parts amount.

| Under `data/parcels/` | Suppressed completion |
|---|---|
| `ochre_trees.json:33` | The windbreak stands. |
| `tidewell_lens.json:46` | The Pan Light shines over the water. |
| `rime_moss.json:39` | The green pool stays warm. |
| `anvil_ice.json:38` | A cold spring runs at Slagback Quarry. |

## Before the first robot

There is one more filter. `ui/subtitles.gd:210–216,237–238` rejects `hint` and `tip` while both `robots_built <= 0` and `CradleMode.current_index() == 0`. That index is a Cradle world slot (`systems/cradle_mode.gd:474–485`). The HUD does not defer those messages. The two sightings under that label are already counted above. The list below is a check of the remaining potential senders, **not a claim that every job can occur with zero robots**.

| Source | What can be missed | Other route or limit |
|---|---|---|
| `systems/thermal_control.gd:137` | Hot or cold instructions | Matched text becomes `warn` **before** this gate (`ui/subtitles.gd:77–84,906–914`). The warning can expire if the condition clears. |
| `story/objectives.gd:3904` | One-time baler lesson | The card can supply the key. Before the first bale a nearly full chest gets a separate floating reminder (3895–3929). |
| `systems/field_relics.gd:171`, `systems/usb_clues.gd:117` | Follow mint light for relic or pink glow for drive | Objects and interaction prompts remain (relics 93–94, USB 152). Both mark the hint attempted before posting. A walk can replace the text with a gold-light instruction or suppress repeats (`story/objectives.gd:4859–4869`). |
| `planet/cd_finds.gd:528`, `planet/games/yard_games.gd:255` | First rubble CD or new game location | The one-time flags can be spent even if filtered. The disc and game board remain. The board advertises instructions and target (243–269). |
| `story/eggs.gd:966,1393` | Duck's design tip, curiosity name, count and award | The duck still squeaks (1124–1129 gives its tip). Nearby triggers use `goal`. Other finds send a separate story line, but can lose the itemized receipt (1375–1397). |
| `ui/extras_cd_list.gd:90,110,113` | Playback access and location for a missing CD | Locked rows show location. Access advice also appears when shuffle is blocked (31–46, 98–113, 157–158). |
| `planet/races/races.gd:727,746` | Loss or timeout tip | The result gives the loss. Only the hint teaches the retry tactic. These calls can repeat. |
| `planet/sites/far_yard.gd:738,880`, `planet/sites/hub_purpose.gd:408,413`, `planet/sites/orbit_sites.gd:368` | Rocket or construction cost, supply limit, wake cost or grounded reason | Failed attempts can repeat. The grounded prompt includes the same reason (355). A refusal sound does not give a price. |
| `plants/composter.gd:91`, `plants/seed_finds.gd:48` | Dormant press and buried seed hints | Manual planting only. The press prompt (80–82) gives the condition. Seed text floats and line 46 checks the filter before spending the hint flag. |
| `systems/robot_builder.gd:549`, `ui/builder_panel.gd:601,609`, `ui/garden_placer.gd:534` | Fragment +25 Parts, crew preset saved, number of parts fitted or storage advice | Conditional paths. The award and edits precede the hints (builder 155–163, panel 598–611, garden 526–536). Presets require a selected robot. I found the fragment listener in `RobotBuilder._ready` (513) but no instance creation in the normal slice, so I have not counted it as an observed loss. |
| `planet/planets/ochre/ochre_signs.gd:224,304`, `planet/planets/ochre/favours/favours.gd:273` | Stuck sign or invalid favour move | The sign can use WREN instead. The favour's note can be read directly (266–274). |
| `planet/planets/rime/jobs/bells.gd:537`, `channel.gd:219,362`, `roadmen.gd:409,791,802` in the same folder | Round, channel and rolling or pushing hints | The bell board redraws and the first error uses `info` (534–539). Channel and rolling reminders can set their local attempt flags before delivery. |
| `planet/planets/rime/fun/piece.gd:208` and its callers | Pennant and note (`fun/favours.gd:88,102,278`), rescue and snowbot jokes (`fun/iced_bot.gd:415`, `fun/snow_bots.gd:366`), ribbon, frame and count (`ice_suns.gd:512,571,573`) | The crew note is readable again (`fun/favours.gd:273–279`). The two sets of jokes mark their lines said before sending. Their exact words have no replay path if suppressed. |

## Recheck in play

1. On Verdance read a USB drive twice across separate saves, once with a personal pin and once with an empty map. Compare the strip, marker label, locked CD row and the site after returning. Check the title and base together.
2. Beat a yard game's master threshold on the first try. Check the live result, the board afterwards and the Locker. Compare with a race whose CD is already owned. Record the wallet before and after.
3. Leave a parcel site during its final wait and compare with staying for the shot. Let a crate expire, then open another. Check what each result explains with sound off. Keep duplicate rewards off the strip.
