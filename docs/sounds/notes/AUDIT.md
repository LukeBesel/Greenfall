# Greenfall sound audit

Commit 283e8edb1 (branch team/new-sounds), audited 2026-12-23 in a separate worktree. Nothing in the game was changed. Nobody has listened: every statement here comes from reading the code or from measuring files and logs.

**How to read the levels.** "Played" = loudness as `tools/build_sounds.py loudness()` measures it (A-weighted, loudest 100 ms, dB) + `volume_db` at the call + `sound_db` trim + bus trim + the slider's start value (sfx 0.9, ui 0.8, jingles 0.8, ambience 0.5). Master is left out (it shifts everything the same). Pitch shift and distance are not counted. For comparison, a scooped piece (`scoop:mat_*`) measured in play: typically -39, loudest -33.
**Never change:** scoop, clink, pop, mat_* (the owner likes them). Rows below that touch a shared name say how to keep the scoop as it is.
**Lengths** of new sounds are proposals. Levels for new sounds follow the brief in /tmp/snd/BRIEF.md.

## Summary of counts

| part | count |
|---|---|
| Silent: names that don't exist | 1 name (`clank`), 5 call sites |
| Silent: sound asked for but muted or dropped | 4 |
| Silent: world actions and events | 25 rows |
| Silent: screens and buttons | 23 rows |
| Repeats: measured rows with a fix | 15 |
| Repeats: from the code alone | 8 |
| Volume: rows (V23 and V24 are "leave") | 28 |

---

# 1. Silent

## 1a. Calls to a name that doesn't exist (never heard)

Checked: every literal name at an `Audio.*` call, plus the names in the robot traits, crew voices, trash piles, intro, Ochre and Anvil film tables. Only `clank` is missing. (Tidewell's film table and Rime's `_snd` pairs were read, not checked by script.)

| # | where | what happens | fix |
|---|---|---|---|
| N1 | planet/planets/tidewell/mail_run.gd:347 | the mail boat's motor is started (the bell plays, the clank doesn't) | new `clank`, 0.4 s, 3 takes, about -26 |
| N2 | planet/planets/tidewell/mail_run.gd:472 | a bell buoy is righted (silent until the bell 1.4 s later) | `clank` |
| N3 | planet/planets/tidewell/mail_run.gd:514 | a letter is posted, the big bell is wound | `clank` |
| N4 | planet/planets/ochre/ochre_last_haul.gd:342 | a crate falls off OH-7's truck: silent | `clank`, or `thud` until then |
| N5 | planet/planets/ochre/ochre_last_haul.gd:451 | the gate opens: silent (the stone's `thud` works) | `clank`, or `clunk` until then |

Also: `Audio.play` returns without a word for an unknown name. A test that checks every literal name against `Audio.has_sound` would have caught this.
`data/sounds/` does not exist at this commit, so the area table is empty and the log shows one "Couldn't open directory" error per run (audio/area_sounds.gd). Harmless; the first area file fixes it.

## 1b. Asked for, but muted or dropped

| # | where | what happens | why it's silent | fix |
|---|---|---|---|---|
| D1 | planet/sites/hub_purpose.gd:411 | **a base wakes**, the biggest reward of a planet | only `music_sting("wake")`, and `Audio.music_sting` (autoload/Audio.gd:969) returns when a song or a mute is on | new one-shot `base_wake`, 2 s, about -24, via `play_turn_now` when the sting can't play |
| D2 | audio/music_hooks.gd:44, 81, 92; plants/composter.gd:106; automation/rocket.gd:317; story/bloom_finale.gd:224 | upgrade, hex clean, level up, composter: same drop while a song plays | same | most have a one-shot beside them. `level_up` (music_hooks.gd:92) and bloom_finale.gd:224 have none: let `play_turn("chime")` stand in |
| D3 | planet/sites/scrap_beetles.gd:669 | a piece taken back from a beetle | plays `clink` with tag `scoop`, which data/sound.json mutes (`scoop:clink` -80) | `Audio.pile(type, 0.2, at)`: the piece's own material |
| D4 | autoload/Audio.gd:663 `hover_spray` | Lumi hovering over water | the loop is built and tested, but no game code calls it | call `Audio.loop("hover_spray", k)` from the ride or motor over water |

## 1c. World actions and events

| # | where | what happens | sound |
|---|---|---|---|
| W1 | player/patch.gd:768-792 | **boost** starts, runs, ends: no sound, on foot or sled | new `boost_on` 0.4 s (3 takes, -30) + `boost_loop` 12 s loop, low |
| W2 | player/patch.gd:779; systems/thermal_control.gd:137 | boost charge empty; booster stopped by heat or frost (toast only) | new `boost_empty` 0.3 s, once per emptying |
| W3 | player/vehicle.gd:109 `_ride` | **the hover-sled has no motor sound** at any speed | new `sled_loop` 12 s loop, pitch and level by speed |
| W4 | player/vehicle.gd:254 `dismount` | getting off (getting on plays `whoosh`) | `whoosh` 1.1, -12, or new `sled_off` 0.4 s |
| W5 | planet/planets/tidewell/mail_boat.gd:91 `leave`, and the whole ride | stepping off the mail boat; its motor while it drives | `whoosh` 0.9, -12; new `boat_loop` 12 s loop |
| W6 | planet/planets/ochre/ochre_last_haul.gd:325-355 | OH-7's truck drives beside Lumi without an engine | new `truck_loop` 12 s loop, by distance |
| W7 | robots/sphere/sphere_fleet.gd:153 | **an ordered robot is ready** ("Return to the Bot Bay"): toast only | `chime` 1.0, -8 through `play_turn` |
| W8 | robots/sphere/sphere_fleet.gd:141 | a robot order starts building (list_detail's buy sound plays when bought there) | `hydraulic` 1.1, -8 from the bay |
| W9 | systems/camp/fabricator_model.gd:153 | the Fabricator works for a minute, sparks fly, no sound | `servo`/`zap` now and then through `play_machine`, 6 to 12 s apart |
| W10 | robots/sphere/sphere_crew.gd:2483 | a stuck robot is freed (counted, toast "reward") | `robot_start` 1.1, -8 |
| W11 | robots/sphere/sphere_crew.gd:2506 | a robot gets stuck and asks for help | `beep` 0.7, -14, once |
| W12 | systems/usb_clues.gd:157 `_read` | E on a USB drive | `find` 1.1, -8 |
| W13 | systems/glim/glim_hat_finds.gd:58 | a hat for Juno found in the trash | `find` 1.0, -6 |
| W14 | scenes/slice_orbit.gd:571 | a paint found while cleaning | `find` 1.15, -8 |
| W15 | story/shards.gd:112 | a memory shard shows under the trash (taking it plays `ding`) | `detector` 1.1, -18, as for a CD |
| W16 | planet/sites/hub_purpose.gd:381 | E on a landmark that can't wake yet: toast only (its two other refusals play `blip`) | `blip` 0.7, -6 |
| W17 | planet/sites/hub_purpose.gd:456 | the base Lumi is at grows a level | `chime` 0.9, -8 through `play_turn` |
| W18 | story/eggs.gd:900-1070 `_effect` (gnome, snail, mural) | E on these again after the first find: they move, no sound | `pop` 0.9, -10 / `squeak` / `click` |
| W19 | planet/sites/yard_site.gd:350 `_stand_scrubbers` | a bought Air Scrubber appears in dust | `thud` 0.9, -8 from its place |
| W20 | story/egg_display.gd:95 `pop_in` | a collected figure pops into its slot | `shelf_set` |
| W21 | story/vision_tvs.gd:493 `told` | a vision is kept (toast) | `find` 0.9, -10 |
| W22 | systems/codex.gd:131 | a new Codex entry: `codex_unlocked` has no listener with a sound | leave silent, or `shelf_set` at most once a minute |
| W23 | systems/extras/album.gd:261 | the album takes an "after" picture | `shutter`, see U9, -14 |
| W24 | autoload/SaveManager.gd:351 | **saving failed**: a warning toast only | `buzz` 1.0, -8 |
| W25 | systems/camp/sled_post.gd:87; ui/juno_hub.gd:324 | the sled is called and can't come: nothing | `buzz` 1.2, -8 |

Read and found to have a sound: hop and landing, scoop, bale press, pickup and drop, planting and watering, bin and depot, far-yard builds, bench repair, machines built, Bot Bay (its screen), Locker, radio, treasures, relics, CDs found, rocket launch, hop flights and landings, Bellford bridge, signal tower, museum plaque and gnome salute, pets, nursery, beetles, events, every step of the Tidewell and Anvil base jobs, Ochre's lamps and garden. Rime has no base jobs with a sound of their own; only its finish film.

## 1d. Screens and buttons

There is no shared button sound: each screen adds its own, so gaps are per screen. **One fix covers most rows:** let the shared button helper play `click` 1.0, -8 on `pressed` unless the button opts out, and add soft open and close sounds. Suggested new: `ui_open` and `ui_close` (0.25 s, 3 takes, -36), `ui_slide` (0.05 s, 3 takes, at most every 0.08 s).

| # | where | silent | sound |
|---|---|---|---|
| U1 | ui/juno_hub.gd:83 `go`, :194 `open`, :231 `close` | **Juno's hub, the game's main menu**: opening the bar, every tab, closing. Map and Codex pages add their own whoosh; robots and music add nothing | `ui_open`, `click` per tab, `ui_close` |
| U2 | ui/juno_hub.gd:329, :437 | lens view on and off | `click` 1.1 / 0.9 |
| U3 | ui/tunes_picker.gd:320, :364 | CD player opens and closes | `cd_case`; `ui_close` |
| U4 | ui/tunes_picker.gd:91, :435, :489, :809 | CD player: pages, choosing a disc or cap, colours (playing a disc does click, :698) | `click` |
| U5 | ui/tunes_picker.gd:671, :693 | a disc can't play now | `buzz` 1.2, -10 |
| U6 | ui/settings_panel.gd:378 `_show_tab` | Settings tabs | `click` |
| U7 | ui/settings_panel.gd:152, :371 | Back, More settings | `click` 0.9, -8 (Back) |
| U8 | ui/settings_panel.gd:440-445, :907; ui/tunes_picker.gd:238 | Master and Music sliders and every slider without a sample | `ui_slide`; a `click` sample on release for Master |
| U9 | ui/photo_mode.gd:902 | taking a photo plays a low `click` (heard, but not a camera) | new `shutter` 0.25 s, -30 |
| U10 | ui/photo_panel.gd:100, :202 | photo Close and sliders | `click`; `ui_slide` |
| U11 | ui/rocket_picker.gd:219, :248, :256, :303 and close | **Fly, Launch home, Other planets**, close (opening plays `blip`) | `confirm` 0.95, -8 for a flight, `click` for the rest |
| U12 | ui/system_map.gd:842-860, :198 | launch and travel buttons, closing the map (opening: `whoosh`) | `confirm` 0.95, -8; `whoosh` 1.1, -14 as ui/globe_view.gd:605 |
| U13 | ui/telescope_view.gd:275, :96 | the bar's buttons, closing | `click`; `ui_close` |
| U14 | ui/ark_bridge.gd:170; ui/document_view.gd:101 | closing the Ark Bridge; closing a letter | `ui_close` |
| U15 | ui/locker_panel.gd:110, :175; ui/locker_cats.gd:94, :133 | Locker close, category arrows, hat and colour picks | `click` |
| U16 | ui/lumi_builder.gd:585, :636 | colour and wear sliders | `ui_slide` |
| U17 | ui/glim_panel.gd:68, :690 | Juno's gear button, "Match Lumi" | `click` |
| U18 | ui/profile_picker.gd:52, :372, :443, :453 | Back, dialog buttons, Cancel, Confirm (delete too) | `click`; `confirm` for yes |
| U19 | ui/world_picker.gd:55; ui/main_menu.gd:852 | Back | `click` 0.9 |
| U20 | ui/pause_menu.gd:378 | resuming with the key (the button clicks) | `click` 0.9, -8 |
| U21 | ui/ending_stats.gd:104; ui/to_be_continued.gd:180; steam/demo_end_screen.gd:89, :94 | Continue, Go on, Keep playing, Title | `click` |
| U22 | ui/crew_board.gd:266 | a robot job refused (every other refusal buzzes) | `buzz` 1.2, -8 |
| U23 | ui/extras_panel.gd:88, :321; ui/upgrade_card.gd:163 | Extras tabs and compare slider; a "max" buy whose price just changed only refreshes | `click`; `buzz` 1.2, -10 |

---

# 2. Repeats

## 2a. Measured

Headless `--autoplay --life-sound`, fresh game, first 30 s skipped. **Verdance 35.1 game minutes** (6836 plays, 195 a minute), **Ochre 16.3** (1445 plays, 89 a minute). Run at 2.5x speed; the stingers' gaps count real time, so they were scaled by 2.5 in the test copy only (restored since). Verdance reached base level 2 and six robots, Ochre stayed at the start. `tools/check_audio.py --repeat` fails 2 sounds on Verdance (`robot:servo` 7 and `robot:crunch` 6 of the same take running) and 1 on Ochre (`tread`).
The scoop's own materials (about 69 a minute, 6 takes each) and `pile:mat_*` are left out: liked.

| # | sound and caller | plays a minute (V / O) | shortest gap s | takes | why it wears | fix |
|---|---|---|---|---|---|---|
| R1 | **one bale**: hydraulic + groan (player/patch.gd:1430-1431), crunch (:1355), thunk (art/feel_fx.gd:68), clunk (:1476), ding (:1483), landing clunk (automation/junk_cube.gd:299) | 5.2 bales, about 36 sounds / 0.9 | 3.6 between bales | 3-4 | seven sounds in 1.4 s, every 5.5 s at the median. The most frequent group after the scoop | `variety.chance` groan 0.35; landing clunk becomes R2; soften thunk, crunch, hydraulic up to 6 dB, not 3 |
| R2 | `clunk`, a bale lands, automation/junk_cube.gd:299 | 5.1 / 0.9 | 0.17 | 4 | the same sound as the hatch 0.2 s earlier, and not placed in the world | tag `bale`; new `bale_land` 0.3 s, 4 takes, -32; min gap 0.6; `play_at` |
| R3 | `tick` for parts, ui/coin_flight.gd:299 | 11.4 / 3.1 | 0.23 | 3 | 399 times at the same pitch (0.85, jitter 0), though very soft (-62) | jitter 0.08; min gap 0.5 for a tag `gear` |
| R4 | `tick` for coins, ui/coin_flight.gd:289 | 2.9 / 6.5 | **0.04** | 3 | bursts: median gap 0.06 s | min gap 0.09 with tag `coins` |
| R5 | `sweep:whoosh`, player/patch.gd:1081 | 8.0 / 4.9 | 1.50 | 4 | sits on its own minimum gap | `variety.chance` 0.5, or min gap 3.0 |
| R6 | `zap`, crash pod sparks, story/crash_site.gd:334 | 0.3 / **5.6** | 1.11 | 3 | on Ochre 91 in 16 minutes; `Audio.play`, so just as loud from across the base | `play_at(…, 6, 30)`, chance 0.4 to 0.15 |
| R7 | `ding`, perfect bale, player/patch.gd:1483 | 4.9 / 0.9 | 0.6 | 3 | nearly every bale (171 of 181) is "perfect", so the reward means little | play only when the streak goes up; else silent |
| R8 | `lumi:squeak`, player/patch.gd:851 | 5.3 / 3.7 | 5.01 | 4 | still at its minimum gap | chance 0.45 to 0.25 |
| R9 | `beam_hum` starts, player/pickup_fx.gd:216 | 7.2 / 3.4 | 0.53 | 1 | a 2 s loop with one take, starting anew each time | a 12 s loop with 0.4 s fades, start at a random point |
| R10 | `tread` starts, audio/life_ambience.gd:293 (Ochre, Tidewell, Rime, Anvil) | - / 6.9 | 0.34 | 1 | the loop stops and restarts at a random point at every stop | let it run on at silence for 3 s before stopping |
| R11 | `buzz`, too heavy to lift, core/pace.gd:220 | 0 / 1.4 | 18.4 | 3 | the same "no" 23 times | once per hex or per piece size (`variety.once_until`) |
| R12 | `coin` + `clunk` + `whoosh` per bale sold, automation/depot.gd:263, 318, 324 | 2.1 each / 0.9 | 0.30 | 3-4 | three sounds per bale; the coin has jitter 0 (its pitch climbs) | from the second bale of a load on, coin only |
| R13 | `robot:servo`, `robot:crunch`, autoload/Audio.gd:460 `pick_take` | 1.6, 1.3 / 0 | 4.3 | 4, 3 | **bug**: "never the same take twice" is remembered per sound name, so Lumi's crunch in between resets the robots' | remember per `tag:sound` |
| R14 | `pop`, a sprout, plants/garden.gd:535 | 1.7 / 0 | - | 4 | grows with the garden | min gap 4 s with tag `sprout` (the pop itself stays) |
| R15 | `chime`, streak step, systems/events.gd:599 | 1.2 / 0 | 1.8 | 3 | a known scale, up to 7 chimes a minute with the rest | only every second step |

No bird, animal or stinger came near a limit (birds 0.06 a minute, stingers under 0.4).

## 2b. From the code alone (the autoplay doesn't get there)

| sound | where | risk | fix |
|---|---|---|---|
| `tidewell_bell`, 1 take, 3.5 s | mail_run.gd:348, 476, 516 | 39 stops on the round, about two thirds of them buoys that ring this one take (pitch steps of 5) | 3 takes, or cut the buoy bell to 1.5 s and -10 |
| `thud`, `sweep`, `ding` for every base job | tidewell/island_jobs.gd:437-468, anvil/foundry_jobs.gd:39-59 | 11 Anvil jobs share four sounds | a sound per material: brick, beam, pot, funnel, 3 takes each |
| `chime` per lamp | ochre/ochre_lamp_line.gd:271 | one for every lamp walked past | soft `ding` -14; `chime` only each fifth |
| `siren`, `charge`: 1 take, jitter 0 | automation/rocket.gd:243, 264 | identical at every launch | fine for a rare event; jitter 0.03 |
| `phone_ring`, `tv_static`: 1 take | story/eggs.gd:710, 961 | the phone rings again each time Lumi passes until answered | at most 2 rings per visit |
| three sounds for one purchase | ui/upgrade_card.gd:176-178 (`buy` + `coin` + `confirm`), plus the `upgrade` sting | four sounds for one press, and `confirm` is the loudest (see V2) | keep `buy` and the sting |
| direct `Audio.play` of `fanfare` and `chime` | automation/hub.gd:382, systems/bloom.gd:314 and 340, systems/achievements.gd:276 and 285, systems/museum.gd:733 and 993, systems/research.gd:780 and 790, systems/contracts.gd:376-418 and 597, systems/events.gd:821, robots/fleet.gd:272 | don't take turns, so they can land on a stinger | `play_turn` |
| "No" has three sounds | `buzz` (most), `blip` 0.7 (hub_purpose, far_yard, orbit_sites, bellford), `error` (outposts, cosmetics, lumi_builder; same files as `buzz`) | one meaning, two sounds | `buzz` everywhere |

---

# 3. Volume

Groups by call site. Middles (median, dB): **small action -38, reward -38, machine -38, UI -48, robot -44, animal -49, film and rocket -37.** Every row more than 5 dB off its group is listed in 3c; the ones worth changing are here.

## 3a. Too loud

| # | sound, where | played | from middle | change |
|---|---|---|---|---|
| V1 | `confirm` on a new machine, systems/camp/machine_reveal.gd:100 | -28.9 | **+9.0** | `sound_db.confirm` **-8**. It has no trim and is on the UI bus, so the Reward slider doesn't reach it either: also `bus_of.confirm` = Jingles |
| V2 | `confirm` on every upgrade, ui/upgrade_card.gd:178 | -31.9 | +6.0 (11 over `buy` in the same press) | the same -8 |
| V3 | `upgrade` (same files), ui/glim_panel.gd:213, planet/bellford/bellford.gd:236 | -28.9, -29.9 | +9, +8 | `sound_db.upgrade` **-9**, `bus_of.upgrade` = Jingles |
| V4 | `bench_on`, audio/music_hooks.gd:67, planet/sites/far_yard.gd:811 | -28.0 | +9.9 | `sound_db.bench_on` **-7**, bus Jingles |
| V5 | `hex_done`, art/feel_fx.gd:80 | -31.6 | +6.3 | `sound_db.hex_done` **-5** (0.7 a minute, the loudest frequent reward) |
| V6 | `clunk`, bale lands hard, automation/junk_cube.gd:299 | -36.6 measured, -23.4 possible at 5 m/s | up to +14.8 | cap at -8 at the call |
| V7 | `beep`, Ochre and Tidewell radio, ochre_last_haul.gd:413 and 593, ochre_lamp_switch.gd:86, harbour_answer.gd:106 | -29 to -31 | +7 to +9 | -8 at the calls; better the recorded `radio` (no synthetic beeps) |
| V8 | `detector`, a robot finds a Lucky Clover, systems/robot_builder.gd:567 | -32.6 | +11.3 | -8 at the call |
| V9 | `tidewell_bell`, mail_run.gd:476, 516 | -29, -26 | +9, +12 | buoys -13 (from -5); the big bell may stay |
| V10 | `rubber_duck` eggs.gd:910; `arcade` :933; `clunk` :952; `clink` :1152 | -26 to -32 | +6 to +13 | -8; -6; -5; leave the clink |
| V11 | `thud` on Anvil's jobs, foundry_jobs.gd:39, 45, 51 | -30 to -32 | +6 to +8 | -4 at each |
| V12 | `clunk`, `steam`, water net, robots/water_net.gd:176-177 | -32, -37 | +12, +7 | -8, -5 |
| V13 | `whoosh`, map flight, ui/globe_view.gd:591, ui/system_map.gd:228 | -30.9 | **+17** in UI | -14 at the call (from -4) |
| V14 | `whoosh`, screens open: globe_view.gd:487, system_map.gd:160, ark_bridge.gd:63, garden_placer.gd:308, telescope_view.gd:536 | -35 to -37 | +11 to +13 | -16 at the call (from -8 or -10) |
| V15 | `whoosh`, a letter or the Codex opens, document_view.gd:86, codex_screen.gd:217 | -39, -41 | +9, +7 | -17 at the call. All UI whooshes also follow the Sound effects slider, not Interface: give them a `ui` name of their own |
| V16 | `thud` when a baler or recycler is set up, auto_baler.gd:83, recycler.gd:137 | -29.0 | +9 | -5 (once per machine, so low priority) |
| V17 | `hull_scrape` -18.0, `engine_cough` -21.9, planet/sites/hub_hop.gd:1805, 933 | | +18, +15 | both belong to a crash landing: -4 only if hops crash often |
| V18 | `beep`, launch countdown, automation/rocket.gd:239, 532 | -27.2 | +9 | -6 at the call |

## 3b. Too quiet, or uneven

| # | sound, where | played | from middle | change |
|---|---|---|---|---|
| V19 | **`servo`**, 35 call sites (eggs, camp, rocket, conveyor, robots) | median -51 | **-7 to -25** | its files are at -42, about 15 dB under the other machine sounds. `sound_db.servo` **+8**, and to keep the rest as it is add `scoop:servo` 0, `robot:servo` 0, `film:servo` 0 |
| V20 | `sweep`, synthesized (autoload/Audio.gd:2131) | takes at -43, -38, -35 | 8 dB between takes | level the three takes to -36 |
| V21 | `sweep`, mail_boat.gd:207; feel_fx.gd:259 | -55, -53 | -17, -15 | +10, +8 at the calls |
| V22 | `chime`, outposts.gd:639 and crash_site.gd:127 | -48 | -10 | +5 |
| V23 | `tick`, coins, coin_flight.gd:289, 299 | -60, -62 | -12, -14 in UI | leave: they are many |
| V24 | rain-style beds on Verdance: `wind_dust` -70, `leaves` -65 | | 16 to 21 under the other planets' beds | leave: the owner asked for less |
| V25 | Ochre `hawk` (6 dB between takes), Tidewell `tern` (6), Rime `ice` (7.5) | -45, -44, -58 | | level the takes in tools/build_planet_sounds.py |
| V26 | Ochre `wren` -41, Anvil `blackbird` -41, Tidewell `gull` -42.5 | | +8.7, +8.4, +7.0 | -6 on each event in data/sound.json planets |
| V27 | Ochre `sign` -62, Rime `ice` -58 | | -13, -9 | +5 on each event |
| V28 | Anvil `yard` bed | -44.6 | +4.8 | -3 (the loudest bed) |

**Rewards against the world:** fanfare -39, chime -38, coin -38, find_rare -37 sit at or under the world's -38: fine. The ones that don't are V1 to V5, all of them sounds with no trim in `sound_db`.

**Suggested block for data/sound.json** (covers V1-V5 and V19):
```json
"sound_db": { "confirm": -8.0, "upgrade": -9.0, "bench_on": -7.0, "hex_done": -5.0,
              "servo": 8.0, "scoop:servo": 0.0, "robot:servo": 0.0, "film:servo": 0.0 },
"bus_of":   { "confirm": "Jingles", "upgrade": "Jingles", "bench_on": "Jingles" }
```
The menus' own `confirm` (crew_board.gd:263, list_detail.gd:708) then lands at -41, between a click and a reward. tests/test_sound_mix.gd may name some of these values.

## 3c. Every call more than 5 dB from its group's middle

Played level, distance from the middle, sound, call sites. Film and rocket sounds are wide on purpose (from an explosion to a footstep). `clink` and `pop` are listed for completeness only. A sound listed twice is played at two levels.


### action n 141 median -38.4
```
 -25.9 +12.5 rubber_duck  eggs.gd:910
 -26.0 +12.4 tidewell_bell mail_run.gd:516
 -29.0  +9.4 tidewell_bell mail_run.gd:476
 -29.2  +9.2 beep         ochre_last_haul.gd:593
 -29.3  +9.1 arcade       eggs.gd:933
 -30.0  +8.4 thud         foundry_jobs.gd:51
 -30.2  +8.2 beep         ochre_last_haul.gd:413
 -30.4  +8.0 clunk        eggs.gd:952
 -31.0  +7.4 thud         foundry_jobs.gd:45 events.gd:775
 -31.2  +7.2 beep         harbour_answer.gd:106 ochre_lamp_switch.gd:86 egg_props_late.gd:122
 -31.3  +7.1 arcade       eggs.gd:937
 -31.9  +6.5 phone_ring   eggs.gd:710
 -32.0  +6.4 thud         foundry_jobs.gd:39
 -32.4  +6.0 clunk        bellford.gd:604 patch.gd:1476
 -32.4  +6.0 clink        eggs.gd:1152
 -32.5  +5.9 land         patch.gd:215
 -32.6  +5.8 dig          eggs.gd:930
 -33.0  +5.4 tidewell_bell mail_run.gd:348
 -33.0  +5.4 thud         island_jobs.gd:443 foundry_jobs.gd:53
 -33.2  +5.2 beep         egg_props_late.gd:88
 -44.8  -6.4 squeak       scrap_beetles.gd:269
 -44.9  -6.5 whoosh       patch.gd:1081
 -45.2  -6.8 beep         patch.gd:2025
 -45.3  -6.9 sweep        mail_run.gd:486
 -45.4  -7.0 clunk        power_fx.gd:62
 -45.8  -7.4 blip         glim_director.gd:253 glim_director.gd:254
 -46.9  -8.5 servo        events.gd:980
 -46.9  -8.5 groan        patch.gd:1431
 -47.3  -8.9 sweep        feel_fx.gd:253
 -47.8  -9.4 blip         scrap_beetles.gd:451
 -48.3  -9.9 pop          garden.gd:535
 -48.8 -10.4 squeak       patch.gd:851
 -48.9 -10.5 servo        eggs.gd:1010 eggs.gd:1030 slice_orbit.gd:1409 camp.gd:282
 -49.9 -11.5 whoosh       pickup_fx.gd:294
 -50.9 -12.5 servo        eggs.gd:810 eggs.gd:991 eggs.gd:1211 signal_tower.gd:141
 -51.9 -13.5 servo        feel_fx.gd:219
 -52.9 -14.5 servo        patch.gd:935
 -53.3 -14.9 sweep        feel_fx.gd:259
 -55.3 -16.9 sweep        mail_boat.gd:207
 -56.9 -18.5 servo        scrap_beetles.gd:270 feel_fx.gd:185
 -63.9 -25.5 servo        pickup_fx.gd:139

```

### reward n 144 median -37.9
```
 -28.0  +9.9 bench_on     far_yard.gd:811 music_hooks.gd:67
 -28.9  +9.0 upgrade      glim_panel.gd:213
 -28.9  +9.0 confirm      machine_reveal.gd:100
 -29.9  +8.0 upgrade      bellford.gd:236
 -31.6  +6.3 hex_done     feel_fx.gd:80
 -31.9  +6.0 confirm      upgrade_card.gd:178 feel_fx.gd:218
 -43.9  -6.0 buy          lumi_builder.gd:540 lumi_builder.gd:554 lumi_builder.gd:614 lumi_builder.gd:800 system_map.gd:1014 stations_panel.gd:32 ark_bridge.gd:332 +5
 -43.9  -6.0 chime        seed_finds.gd:43 feel_fx.gd:256
 -44.9  -7.0 sparkle      hotbar.gd:214
 -45.9  -8.0 buy          lumi_builder.gd:707
 -47.9 -10.0 chime        outposts.gd:639 crash_site.gd:127

```

### ui n 157 median -47.9
```
 -30.9 +17.0 whoosh       system_map.gd:228 globe_view.gd:591
 -34.9 +13.0 whoosh       system_map.gd:160 ark_bridge.gd:63 garden_placer.gd:308 globe_view.gd:487
 -36.4 +11.5 clink        scratched_cd_ui.gd:279
 -36.9 +11.0 whoosh       telescope_view.gd:536
 -38.3  +9.6 pop          settings_panel.gd:428
 -38.9  +9.0 whoosh       document_view.gd:86 globe_view.gd:605
 -39.9  +8.0 click        events.gd:1112
 -40.9  +7.0 whoosh       codex_screen.gd:217
 -41.8  +6.1 blip         rocket_picker.gd:115
 -41.9  +6.0 crunch       scratched_cd_ui.gd:278
 -53.9  -6.0 click        list_detail.gd:663
 -53.9  -6.0 tick         slice_orbit.gd:1415 camp.gd:290
 -53.9  -6.0 buzz         glim_director.gd:237
 -54.9  -7.0 focus        main_menu.gd:665 profile_picker.gd:189 world_picker.gd:107
 -55.9  -8.0 buzz         glim_director.gd:514
 -59.9 -12.0 tick         coin_flight.gd:289
 -61.9 -14.0 tick         coin_flight.gd:299

```

### film/rocket n 102 median -36.5
```
 -17.0 +19.5 bay_release  intro.gd:2013
 -17.6 +18.9 engine_blast intro.gd:1734
 -17.6 +18.9 dome_break   intro.gd:1800
 -18.0 +18.5 hull_scrape  hub_hop.gd:1805
 -19.3 +17.2 lift_off     rocket.gd:275
 -19.7 +16.8 pod_crash    intro.gd:2346
 -20.0 +16.5 bay_release  intro.gd:1977
 -21.1 +15.4 pod_door     intro.gd:1971
 -21.9 +14.6 engine_cough hub_hop.gd:933
 -22.0 +14.5 bay_release  homecoming.gd:250
 -23.4 +13.1 lift_off_fails hub_hop.gd:914
 -23.6 +12.9 roar         rocket.gd:289
 -24.1 +12.4 roar         rocket.gd:486
 -24.3 +12.2 lift_off     hub_hop.gd:914
 -25.1 +11.4 charge       rocket.gd:331
 -25.6 +10.9 impact       intro.gd:1818
 -26.1 +10.4 air_out      intro.gd:1801
 -26.9  +9.6 whoosh       rocket.gd:316
 -27.1  +9.4 charge       rocket.gd:264
 -27.2  +9.3 beep         rocket.gd:239 rocket.gd:532
 -27.9  +8.6 hull_flex    intro.gd:1735
 -28.6  +7.9 detector     first_seed.gd:466
 -28.9  +7.6 steam        rocket.gd:262
 -28.9  +7.6 whoosh       rocket.gd:319 rocket.gd:447
 -29.9  +6.6 ark_arrive   verdance_ending.gd:634
 -30.1  +6.4 meteor_pass  intro.gd:1572 intro.gd:1710
 -30.4  +6.1 clunk        rocket.gd:297 rocket.gd:498
 -30.9  +5.6 steam        rocket.gd:248 rocket.gd:499
 -30.9  +5.6 sparkle      rocket.gd:332
 -31.0  +5.5 thud         rocket.gd:497
 -31.1  +5.4 meteor_pass  intro.gd:1585
 -31.2  +5.3 beep         rocket.gd:227
 -41.9  -5.4 steam        hub_hop.gd:1841
 -41.9  -5.4 radio        intro.gd:2684
 -41.9  -5.4 chime        core_charge.gd:443
 -42.4  -5.9 clunk        intro.gd:2607
 -42.9  -6.4 whoosh       hub_hop.gd:1702
 -43.9  -7.4 hydraulic    rocket.gd:223
 -43.9  -7.4 chime        bloom_finale.gd:335
 -44.3  -7.8 hop          intro.gd:2406
 -44.9  -8.4 hydraulic    hub_hop.gd:1840
 -44.9  -8.4 servo        rocket.gd:263
 -45.5  -9.0 land         intro.gd:2550
 -46.9 -10.4 hydraulic    hub_hop.gd:1493 hub_hop.gd:1591
 -46.9 -10.4 servo        rocket.gd:511
 -47.9 -11.4 click        vision_player.gd:114
 -48.4 -11.9 chirp        bloom_finale.gd:214 bloom_finale.gd:214
 -48.9 -12.4 servo        rocket.gd:222 rocket.gd:295
 -48.9 -12.4 radio        intro.gd:2358
 -50.3 -13.8 hop          intro.gd:1493
 -50.9 -14.4 servo        intro.gd:2601
 -54.9 -18.4 servo        intro.gd:2538
 -58.9 -22.4 servo        intro.gd:2551
 -60.9 -24.4 servo        intro.gd:2595

```

### machine n 41 median -38.2
```
 -23.4 +14.8 clunk        junk_cube.gd:299
 -29.0  +9.2 thud         auto_baler.gd:83 recycler.gd:137
 -30.4  +7.8 clunk        recycler.gd:138 depot.gd:358
 -30.9  +7.3 steam        recycler.gd:236
 -31.4  +6.8 clunk        auto_baler.gd:84
 -32.4  +5.8 clunk        conveyor.gd:124 outpost.gd:165 depot.gd:324
 -48.9 -10.7 servo        recycler.gd:198
 -50.2 -12.0 zap          crash_site.gd:334
 -50.9 -12.7 servo        conveyor.gd:125 auto_baler.gd:191 bin_fire.gd:132
 -51.9 -13.7 servo        auto_baler.gd:257
 -54.9 -16.7 servo        conveyor.gd:333
 -58.9 -20.7 servo        outpost.gd:179

```

### animal n 7 median -49.4
```
 -40.5  +8.9 quack        story_sfx.gd:4
 -54.6  -5.2 bird         hex_levels.gd:351

```

### robot n 19 median -43.9
```
 -32.4 +11.5 clunk        water_net.gd:176
 -32.6 +11.3 detector     robot_builder.gd:567
 -36.4  +7.5 clunk        robot_builder.gd:275
 -36.9  +7.0 steam        water_net.gd:177
 -38.4  +5.5 clunk        robot.gd:571 robot.gd:939
 -50.9  -7.0 servo        fleet.gd:232
 -52.9  -9.0 servo        robot.gd:100
 -54.9 -11.0 servo        robot_builder.gd:276
 -56.9 -13.0 servo        robot.gd:922
 -58.9 -15.0 servo        robot.gd:552
 -60.9 -17.0 servo        robot.gd:554
```

## 3d. All single sounds

File loudness in dB; "played" over all direct calls that are not muted.

| sound | takes | length s | file loudness | take spread | bus | trim | calls | played min / median / max |
|---|---|---|---|---|---|---|---|---|
| air_out | 2 | 3.10 | -20.2 | 0.2 | SFX | 0 | 2 | -32 / -29 / -26 |
| anvil_air | 1 | 8.05 | -26.0 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| anvil_birds | 1 | 5.05 | -29.0 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| anvil_cooling | 1 | 8.94 | -27.2 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| anvil_furnace | 1 | 12.29 | -23.0 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| anvil_pour | 1 | 8.05 | -24.0 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| anvil_quench | 1 | 5.05 | -25.4 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| anvil_ring | 1 | 6.30 | -26.0 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| anvil_shoots | 1 | 4.55 | -31.2 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| arcade | 1 | 0.90 | -24.4 | 0.0 | SFX | 0 | 2 | -31 / -30 / -29 |
| ark_arrive | 1 | 18.05 | -24.0 | 0.0 | SFX | 0 | 1 | -30 / -30 / -30 |
| aurora_shimmer | 1 | 10.05 | -25.0 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| bay_release | 1 | 2.99 | -15.1 | 0.0 | SFX | 0 | 3 | -22 / -20 / -17 |
| beep | 4 | 0.22 | -24.3 | 0.4 | SFX | 0 | 17 | -45 / -33 / -27 |
| bench_on | 3 | 2.60 | -24.1 | 0.3 | SFX | 0 | 2 | -28 / -28 / -28 |
| bin_spill | 3 | 0.37 | -27.3 | 2.2 | SFX | 0 | 1 | -35 / -35 / -35 |
| bird | 4 | 0.48 | -33.6 | 2.6 | Ambience | 0 | 3 | -55 / -51 / -51 |
| blip | 5 | 0.06 | -32.9 | 0.8 | SFX | 0 | 23 | -48 / -40 / -38 |
| buy | 3 | 0.40 | -27.0 | 0.0 | Jingles | -11 | 30 | -46 / -43 / -42 |
| buzz | 3 | 0.32 | -38.0 | 0.0 | UI | 0 | 41 | -56 / -48 / -48 |
| cd_case | 3 | 0.26 | -39.6 | 1.2 | UI | 0 | 2 | -48 / -48 / -48 |
| charge | 1 | 2.37 | -24.2 | 0.0 | SFX | 0 | 3 | -37 / -27 / -25 |
| chime | 3 | 1.50 | -22.0 | 0.0 | Jingles | -8 | 55 | -48 / -38 / -34 |
| chirp | 8 | 0.71 | -33.4 | 4.3 | Ambience | 0 | 3 | -49 / -48 / -48 |
| click | 4 | 0.09 | -35.0 | 0.0 | UI | -3 | 80 | -54 / -48 / -40 |
| clink | 10 | 0.18 | -27.5 | 6.3 | SFX | 0 | 12 | -42 / -35 / -32 |
| clunk | 4 | 0.75 | -24.5 | 0.1 | SFX | -3 | 36 | -45 / -34 / -23 |
| coin | 3 | 0.55 | -26.0 | 0.0 | Jingles | -5 | 8 | -41 / -38 / -37 |
| confirm | 3 | 0.73 | -24.0 | 0.0 | UI | 0 | 6 | -35 / -32 / -29 |
| coo | 5 | 1.20 | -32.3 | 2.3 | Ambience | 0 | 0 | by data or not called directly |
| cradle_drive | 1 | 4.00 | -25.9 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| crew_bed | 4 | 0.36 | -31.6 | 1.7 | SFX | 0 | 0 | by data or not called directly |
| crew_net | 5 | 0.50 | -25.2 | 3.7 | SFX | 0 | 0 | by data or not called directly |
| crew_pick | 6 | 0.16 | -29.4 | 1.5 | SFX | 0 | 0 | by data or not called directly |
| crew_roll | 3 | 1.80 | -30.7 | 1.1 | SFX | 0 | 0 | by data or not called directly |
| crew_tip | 4 | 0.90 | -32.6 | 0.9 | SFX | 0 | 0 | by data or not called directly |
| crickets | 1 | 12.00 | -41.4 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| crunch | 3 | 0.67 | -27.0 | 0.0 | SFX | -4 | 7 | -44 / -41 / -35 |
| detector | 3 | 0.12 | -21.7 | 0.2 | SFX | 0 | 3 | -41 / -33 / -29 |
| dig | 3 | 0.56 | -24.7 | 0.0 | SFX | -3 | 5 | -45 / -35 / -33 |
| ding | 3 | 0.95 | -23.0 | 0.0 | Jingles | -4 | 18 | -41 / -35 / -33 |
| dome_break | 1 | 3.06 | -14.7 | 0.0 | SFX | 0 | 1 | -18 / -18 / -18 |
| engine_blast | 1 | 5.05 | -14.7 | 0.0 | SFX | 0 | 1 | -18 / -18 / -18 |
| engine_cough | 3 | 1.05 | -21.1 | 0.0 | SFX | 0 | 1 | -22 / -22 / -22 |
| error | 3 | 0.32 | -38.0 | 0.0 | UI | 0 | 5 | -48 / -46 / -46 |
| fanfare | 2 | 2.03 | -22.0 | 0.0 | Jingles | -7 | 24 | -41 / -39 / -35 |
| find | 4 | 0.85 | -24.4 | 0.7 | Jingles | -6 | 0 | by data or not called directly |
| find_rare | 2 | 1.60 | -23.0 | 0.7 | Jingles | -6 | 4 | -37 / -37 / -37 |
| flutter | 3 | 1.12 | -37.4 | 1.9 | Ambience | 0 | 0 | by data or not called directly |
| focus | 3 | 0.13 | -35.0 | 0.0 | UI | 0 | 9 | -55 / -47 / -47 |
| frog | 6 | 0.64 | -37.3 | 2.3 | Ambience | 0 | 0 | by data or not called directly |
| glasswing_call | 5 | 0.94 | -34.3 | 0.8 | Ambience | 0 | 0 | by data or not called directly |
| glitch | 1 | 0.35 | -28.5 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| groan | 3 | 1.42 | -32.0 | 0.0 | SFX | -6 | 1 | -47 / -47 / -47 |
| gull | 5 | 1.45 | -36.8 | 0.9 | Ambience | 0 | 0 | by data or not called directly |
| hex_done | 3 | 0.70 | -26.7 | 0.5 | Jingles | 0 | 1 | -32 / -32 / -32 |
| hop | 3 | 0.20 | -30.4 | 1.9 | SFX | 0 | 4 | -50 / -42 / -40 |
| hull_flex | 3 | 2.80 | -20.0 | 0.1 | SFX | 0 | 3 | -39 / -34 / -28 |
| hull_scrape | 1 | 2.40 | -18.1 | 0.0 | SFX | 0 | 1 | -18 / -18 / -18 |
| hydraulic | 3 | 1.42 | -27.0 | 0.0 | SFX | -6 | 20 | -47 / -40 / -36 |
| ice_crack | 1 | 8.95 | -17.2 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| ice_groan | 2 | 5.02 | -19.1 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| impact | 3 | 2.55 | -16.7 | 0.0 | SFX | 0 | 1 | -26 / -26 / -26 |
| incoming | 1 | 1.15 | -15.2 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| insects | 1 | 8.00 | -41.4 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| lake_lap | 1 | 12.00 | -23.6 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| land | 3 | 0.16 | -32.6 | 0.6 | SFX | 0 | 3 | -46 / -34 / -32 |
| lapping | 1 | 8.00 | -31.5 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| lift_off | 1 | 5.65 | -15.4 | 0.0 | SFX | 0 | 2 | -24 / -22 / -19 |
| lift_off_fails | 1 | 3.94 | -14.5 | 0.0 | SFX | 0 | 1 | -23 / -23 / -23 |
| longback_breath | 4 | 2.77 | -36.3 | 3.5 | Ambience | 0 | 0 | by data or not called directly |
| mat_cloth | 6 | 0.26 | -27.4 | 1.7 | SFX | 0 | 0 | by data or not called directly |
| mat_electronics | 6 | 0.24 | -27.9 | 0.9 | SFX | 0 | 0 | by data or not called directly |
| mat_glass | 6 | 0.26 | -27.6 | 1.0 | SFX | 0 | 0 | by data or not called directly |
| mat_metal | 6 | 0.30 | -26.9 | 0.6 | SFX | 0 | 0 | by data or not called directly |
| mat_organic | 6 | 0.24 | -26.0 | 0.6 | SFX | 0 | 0 | by data or not called directly |
| mat_paper | 6 | 0.24 | -27.3 | 2.4 | SFX | 0 | 0 | by data or not called directly |
| mat_plastic | 6 | 0.18 | -27.3 | 1.7 | SFX | 0 | 0 | by data or not called directly |
| mat_rubber | 6 | 0.24 | -33.9 | 1.9 | SFX | 0 | 0 | by data or not called directly |
| mat_wood | 6 | 0.20 | -28.5 | 2.7 | SFX | 0 | 0 | by data or not called directly |
| meow | 3 | 0.62 | -29.0 | 1.7 | Ambience | 0 | 0 | by data or not called directly |
| meteor_pass | 3 | 3.22 | -21.2 | 0.1 | SFX | 0 | 3 | -31 / -30 / -30 |
| mew | 4 | 0.36 | -32.3 | 0.9 | Ambience | 0 | 2 | -49 / -49 / -49 |
| mossback_tuck | 4 | 0.78 | -40.1 | 1.1 | Ambience | 0 | 0 | by data or not called directly |
| ochre_fall | 1 | 6.05 | -23.2 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| ochre_glint | 1 | 2.53 | -27.0 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| ochre_pond | 1 | 6.05 | -26.2 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| ochre_pump | 1 | 6.55 | -24.0 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| ochre_seep | 1 | 6.05 | -29.1 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| ochre_stream | 1 | 5.55 | -24.2 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| ochre_swell | 1 | 7.15 | -24.1 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| ochre_well | 1 | 6.55 | -24.0 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| phone_ring | 1 | 2.65 | -23.0 | 0.0 | SFX | 0 | 1 | -32 / -32 / -32 |
| pile_slump | 4 | 1.10 | -24.4 | 0.9 | SFX | 0 | 0 | by data or not called directly |
| pod_crash | 1 | 5.55 | -17.8 | 0.0 | SFX | 0 | 1 | -20 / -20 / -20 |
| pod_door | 1 | 1.65 | -17.2 | 0.0 | SFX | 0 | 1 | -21 / -21 / -21 |
| pod_fall | 1 | 5.01 | -14.1 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| pod_hatch | 1 | 2.45 | -18.3 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| pop | 4 | 0.12 | -27.4 | 1.8 | SFX | -4 | 10 | -48 / -38 / -34 |
| quack | 4 | 0.41 | -31.4 | 0.7 | Ambience | 0 | 1 | -40 / -40 / -40 |
| radio | 3 | 0.53 | -28.0 | 0.0 | SFX | 0 | 3 | -49 / -42 / -39 |
| reentry | 1 | 6.25 | -15.4 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| roar | 3 | 3.25 | -20.2 | 0.0 | SFX | -4 | 5 | -41 / -36 / -24 |
| robot_start | 3 | 0.43 | -31.0 | 2.4 | SFX | 0 | 1 | -39 / -39 / -39 |
| rubber_duck | 3 | 0.65 | -23.0 | 0.0 | SFX | 0 | 1 | -26 / -26 / -26 |
| scoop:servo | 4 | 0.30 | -42.9 | 0.9 | SFX | 0 | 0 | by data or not called directly |
| scoop:sparkle | 3 | 0.60 | -27.2 | 2.9 | SFX | 0 | 0 | by data or not called directly |
| scoop:whoosh | 4 | 0.35 | -26.1 | 0.5 | SFX | 0 | 0 | by data or not called directly |
| seal | 3 | 0.80 | -37.1 | 0.9 | Ambience | 0 | 0 | by data or not called directly |
| servo | 4 | 0.38 | -42.0 | 0.0 | SFX | 0 | 35 | -64 / -51 / -45 |
| shelf_set | 3 | 0.26 | -36.1 | 1.6 | UI | 0 | 1 | -46 / -46 / -46 |
| ship_alarm | 1 | 3.25 | -27.0 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| siren | 1 | 2.65 | -27.0 | 0.0 | SFX | 0 | 1 | -34 / -34 / -34 |
| skipper_click | 6 | 0.74 | -49.1 | 2.0 | Ambience | 0 | 0 | by data or not called directly |
| song | 8 | 0.95 | -32.2 | 1.9 | Ambience | 0 | 0 | by data or not called directly |
| sparkle | 3 | 1.12 | -29.0 | 0.0 | Jingles | 0 | 10 | -45 / -37 / -31 |
| squeak | 4 | 0.20 | -31.9 | 1.8 | SFX | 0 | 7 | -49 / -41 / -39 |
| steam | 3 | 1.45 | -26.0 | 0.0 | SFX | 0 | 10 | -47 / -36 / -29 |
| steam_breath | 1 | 5.30 | -25.3 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| sweep | 3 | 1.40 | -38.4 | 7.7 | SFX | 0 | 11 | -55 / -43 / -41 |
| thud | 4 | 0.60 | -28.1 | 0.2 | SFX | 0 | 23 | -41 / -35 / -29 |
| thunk | 3 | 0.63 | -30.0 | 0.0 | SFX | -4 | 1 | -39 / -39 / -39 |
| tick | 3 | 0.09 | -44.0 | 0.0 | UI | 0 | 4 | -62 / -57 / -54 |
| tidewell_bell | 1 | 3.45 | -23.1 | 0.0 | SFX | 0 | 3 | -33 / -29 / -26 |
| tidewell_fish | 1 | 4.85 | -31.1 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| tidewell_lamps | 1 | 5.43 | -29.0 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| tidewell_reef | 1 | 7.55 | -26.0 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| tidewell_still | 1 | 7.05 | -31.1 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| tidewell_tide | 1 | 12.12 | -21.1 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| tidewell_watch | 1 | 7.05 | -28.2 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| tv_static | 1 | 0.95 | -29.0 | 0.0 | SFX | 0 | 3 | -42 / -38 / -36 |
| upgrade | 3 | 0.73 | -24.0 | 0.0 | SFX | 0 | 2 | -30 / -29 / -29 |
| whoosh | 4 | 0.69 | -26.0 | 0.0 | SFX | 0 | 30 | -50 / -35 / -27 |
| wind | 1 | 9.00 | -37.5 | 0.0 | SFX | 0 | 0 | by data or not called directly |
| zap | 3 | 0.19 | -25.3 | 0.5 | SFX | 0 | 2 | -50 / -44 / -38 |

### Planet recordings and beds (Ambience slider at its start, bed at full)
```
loop median -49.4
verdance  life loop dirty        wind_dust         -69.9 -20.6 takes spread 0.0
verdance  life loop green        leaves            -65.4 -16.1 takes spread 0.0
ochre     loop                   wind.ogg          -53.7  -4.4 takes spread 0.0
ochre     life loop dirty        sand.ogg          -51.6  -2.2 takes spread 0.0
ochre     life loop green        dusk.ogg          -49.8  -0.4 takes spread 0.0
ochre     life loop moving       tread.ogg         -47.8  +1.6 takes spread 0.0
tidewell  loop                   sea.ogg           -49.0  +0.4 takes spread 0.0
tidewell  life loop dirty        dock.ogg          -48.2  +1.1 takes spread 0.0
tidewell  life loop green        lap.ogg           -47.5  +1.9 takes spread 0.0
tidewell  life loop moving_land  tread.ogg         -50.6  -1.2 takes spread 0.0
tidewell  life loop moving_water tread_water.ogg   -46.8  +2.6 takes spread 0.0
rime      loop                   wind.ogg          -47.6  +1.8 takes spread 0.0
rime      life loop dirty        drift.ogg         -53.1  -3.8 takes spread 0.0
rime      life loop green        melt.ogg          -47.5  +1.9 takes spread 0.0
rime      life loop moving       tread.ogg         -48.5  +0.9 takes spread 0.0
anvil     loop                   hum.ogg           -51.0  -1.6 takes spread 0.0
anvil     loop                   wires.ogg         -52.4  -3.0 takes spread 0.0
anvil     life loop dirty        yard.ogg          -44.6  +4.8 takes spread 0.0
anvil     life loop green        brook.ogg         -49.7  -0.4 takes spread 0.0
anvil     life loop moving       tread.ogg         -49.0  +0.4 takes spread 0.0
event median -49.5
verdance  life event             amb_creak         -59.2  -9.7 takes spread 3.2
verdance  life event             song              -71.3 -21.8 takes spread 1.9
ochre     event                  sign.ogg          -62.1 -12.6 takes spread 2.9
ochre     life event             wren.ogg          -40.8  +8.7 takes spread 0.0
ochre     life event             hawk.ogg          -45.4  +4.1 takes spread 6.1
tidewell  event                  bell.ogg          -54.8  -5.3 takes spread 0.0
tidewell  life event             gull.ogg          -42.5  +7.0 takes spread 2.4
tidewell  life event             tern.ogg          -44.5  +5.0 takes spread 6.2
tidewell  life event             frog.ogg          -51.0  -1.5 takes spread 0.3
rime      event                  ice.ogg           -58.3  -8.8 takes spread 7.5
rime      life event             chickadee.ogg     -44.9  +4.6 takes spread 2.4
rime      life event             raven.ogg         -48.0  +1.5 takes spread 2.1
anvil     event                  groan.ogg         -55.2  -5.7 takes spread 1.1
anvil     event                  fall.ogg          -54.9  -5.4 takes spread 1.0
anvil     life event             blackbird.ogg     -41.1  +8.4 takes spread 2.2
anvil     life event             songbird.ogg      -45.0  +4.5 takes spread 3.3
```

---

# 4. Not checked, and limits

- Nobody listened. "Wears" and "loud" are counts and dB, not a judgement by ear.
- The score's stingers (upgrade, level_up, wake, hex_clean, robot_built, motif) are played note by note and have no file: their level isn't measured. data/sound.json says they were brought down by 6 dB.
- Not run: Tidewell, Rime, Anvil, the endings and films. Their rows come from the code.
- The autoplay buys and builds through code, so screens, buttons, the sled, boost and photo mode are not in the counts.
- Verdance ran 35 minutes and Ochre 16, one run each. Ochre stayed near its start, so its later sounds are not counted.
- Levels in code that depend on speed or distance use the loudest number written in the line. Where the log measured a call, the measured value is given.
- Four calls build name and level from variables (hub_hop.gd:1774, the Tidewell, Anvil and Ochre film tables): names read, played level not worked out.
- The runs used `--fresh` in this machine's normal Godot user folder, not a separate one. Godot wrote its log there.
- Line numbers are those of commit 283e8edb1.
