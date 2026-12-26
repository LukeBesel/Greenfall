# Sound pairs at builds, wakes, levels and goals

Source audit of `31e8c85eb`. I followed the calls from the globe, its live panels and the
signals they emit. I did not run Godot or listen to a mix. **No runtime changes.** I found
repeat requests, but no unconditional second start of the same effect for the same beat.
The first listening checks should be a paid machine build and a hex promotion that also
levels Lumi. Those paths can put two reward sounds close together even with the queue.

## How to read the pairs

- **Together** means two direct requests in one callback or synchronous signal chain.
  The actual start still depends on assets, film state, range, mute, voice limits and available players.
- **Same key** uses `tag:sound`, or the sound alone. The second request inside 40 ms of
  game time normally drops, including two in one frame. Pitch and gain do not make a
  new key. See `autoload/Audio.gd:441-509`, `core/sound_cfg.gd:56-60` and
  `data/sound.json:126-127`. A different key can pass even if it serves a similar purpose.
- **Turn** means a queued request. The highest rank wins the 120 ms collection window.
  A 4 s turn then admits only a higher rank to wait. Lower or equal requests drop.
  A name also has its own gap, normally 1.5 s, 0.8 s for `upgrade` and 8 s for `level_up`.
  See `autoload/Audio.gd:1128-1199` and `data/sound.json:90-92`. Raw `play` bypasses that
  queue. The film filter also applies to pending turns (`autoload/Audio.gd:1097-1114`).

## Build and repair

| Moment | Sounds and timing | File and line | Proposal |
| --- | --- | --- | --- |
| Build a conveyor, recycler or auto-baler from the base list | The machine calls `confirm` and `whoosh` on reveal, then `buy`. The list calls `buy` and `confirm` again on success. Each identical pair shares one key. The first `buy` and first `confirm` are different recordings and can start together. | `ui/bench_lists.gd:394-407`, `systems/camp/hub_builds.gd:330-333`, `automation/stations.gd:177-190`, `systems/camp/machine_reveal.gd:40-51` and `systems/camp/machine_reveal.gd:111-113`, `ui/list_detail.gd:807-813` | Check one purchase in the sound log first. If still crowded, try keeping the receipt on purchase and the reveal on close. Suppressing the list alone would leave both distinct cues. |
| Build a telescope or museum | The same two repeated keys, with `buy` before the reveal. The telescope's other `whoosh` belongs to opening its view. | `systems/camp/hub_builds.gd:334-343`, `automation/telescope.gd:122-143`, `systems/museum.gd:457`, `ui/list_detail.gd:810-812` | Keep the opening cue separate. Use the same listening check as for stations. |
| Close a screen after a reveal | `whoosh` at setup, then another `whoosh` only if a processing frame found a modal and a later one found it gone. The latter can coincide with other held reveals, all on the same key. | `systems/camp/machine_reveal.gd:111-133` | Keep the second cue for the visible puff. Check a batch of two builds before closing the list. |
| Buy a robot | `robot_hello` aliases `robot_start`. A new robot enters `hello` before the build event. The crew poll skips first sight and only sounds a transition for an already seen unit. `robot_built` is a separate turn. The purchase row opts out of list sounds. | `robots/sphere/sphere_fleet.gd:306-315`, `audio/music_hooks.gd:47-50`, `autoload/Audio.gd:140`, `audio/crew_sounds.gd:115-133`, `ui/bench_bots.gd:428-434` | Keep the build greeting and later crew greetings. They use different keys, so preserve the first-sight check. |
| Repair a home bench or build a far bench | `bench_on` takes the turn immediately. The two lamp paths are distinct. A repeated immediate request is gap-guarded. The tutorial `ding` has lower rank. Other far machines request `hydraulic` and a queued `chime` instead. | `systems/camp/camp.gd:293`, `systems/camp/yard_art.gd:913-915`, `audio/music_hooks.gd:66-67`, `planet/sites/far_yard.gd:884-890` and `planet/sites/far_yard.gd:905-909`, `story/tutorial.gd:328`, `autoload/Audio.gd:1152-1164` | Keep the lamp cue. Test a repair that also advances the checklist. |
| Upgrade a base | The older panel asks for `buy` and `fanfare`. The hub's own `fanfare` waits 2.6 s and requires visuals. The globe disables those visuals and uses the list for its base level. | `ui/hub_panel.gd:133-137`, `automation/hub.gd:305-307` and `automation/hub.gd:381-385`, `scenes/slice_orbit.gd:1314-1318`, `ui/bench_lists.gd:265`, `ui/upgrades_screen.gd:337-345` | Do not count the older panel and the globe list as simultaneous handlers. |
| Buy a tool upgrade | `buy` and `confirm` together, plus an `upgrade` turn. The recorded effect named `upgrade` shares files with `confirm`, but this hook asks the score for a sting. A pod stage change can add a quiet raw `chime`. | `ui/bench_lists.gd:82`, `autoload/Economy.gd:381`, `ui/list_detail.gd:810-812`, `audio/music_hooks.gd:42-44`, `story/crash_site.gd:120-127`, `data/sound_files.json:174-183` and `data/sound_files.json:228-231` | Compare a stage-changing purchase with an ordinary one. Keep the stage change audible if the receipt is simplified. |

The automatic button sound waits for the control's own handler. It skips a recent playing
effect within 60 ms (`ui/ui_sounds.gd:14`, `ui/ui_sounds.gd:109-134`). A queued sting
alone has yet to start and does not provide that protection.

## Wake

| Moment | Sounds and timing | File and line | Proposal |
| --- | --- | --- | --- |
| A landmark wakes | `base_wake` and the `wake` sting are alternatives. Only a closed music gate asks for the recorded fallback. The sting checks that same gate before asking. Both use rank `wake`. | `planet/sites/wake/wake_moment.gd:222-226`, `autoload/Audio.gd:1045-1058`, `data/sounds/core.json:9-10` | Keep both. Check once under a song and once with the score free. |
| A wake starts before its landmark stands, or is cut short | Immediate fallback and delayed `wake` look like two calls. Late replay sets the delay to −1. A scheduled cue clears its delay before sounding. Stop only takes a still-pending cue. | `planet/sites/hub_purpose.gd:418-419`, `planet/sites/wake/wake_moment.gd:147-159`, `planet/sites/wake/wake_moment.gd:240-242`, `planet/sites/wake/wake_moment.gd:278-280` and `planet/sites/wake/wake_moment.gd:376-380` | Preserve the pending check. Test leaving before the view opens and returning after construction. |
| Bells, music boxes and lamps | `wake_bell`, `tidewell_bell` and `chime` form a fallback chain. The carousel chooses `wake_musicbox` or `chime`. Even a lamp act scheduled at zero waits before its `wake_lamp` or `tick`. | `planet/sites/wake/act_bell.gd:172-173`, `planet/sites/wake/wake_act.gd:90-94`, `planet/sites/wake/act_carousel.gd:129-132`, `planet/sites/wake/act_lamps.gd:43-44` and `planet/sites/wake/act_lamps.gd:61-77` | Keep the fallbacks. A long wake turn can still begin near a later act. Check Bell Moorings on a quick arrival. |
| Anvil, Twin Flues | At 3.2 s the two flues request the same `an_fun_flue_hoot` or fallback `roar`, from different positions at different pitches. Their untagged key is the same. The second request normally drops, even though two vents animate. | `planet/planets/anvil/fun/machines_b.gd:56-69`, `planet/planets/anvil/fun/machines_b_rig.gd:62-77` and `planet/planets/anvil/fun/machines_b_rig.gd:659-670` | Keep the shared key. If both vents should answer distinctly, stagger the second call after listening. |
| Anvil, Switchback Yard | The release asks for `thunk` and `ball_roll` at 1 s. Contact asks for `thud` and `big_bell` at 7.65 s. These describe different parts of each impact. An absent roll has an empty fallback. | `data/planets/anvil/fun/machines_a.json:4` and `data/planets/anvil/fun/machines_a.json:252-258`, `planet/planets/anvil/fun/machines_a.gd:195-205` and `planet/planets/anvil/fun/machines_a.gd:235-237` | Keep the impact and the bell. Look for the resolved key in the log before counting the roll. |
| Wake completes a story step or a base goal | The wake gives its own cue a 3 s window. The story step skips its `chime` if completed inside the window. A `hubs_woken` goal in that window pays quietly, skipping `coin` and its turn. | `planet/sites/hub_purpose.gd:418-421`, `story/objectives.gd:2115-2117` and `story/objectives.gd:2157-2164`, `story/goals.gd:467-470` | Keep both guards. They cover separate completion paths. The window begins at the wake request even if playback is delayed. |

I matched each non-home hub id to the wake plans in `data/wakes/`. Verdance has no
planet file there. Ochre has 7 plans, Tidewell 11, Rime 15 and Anvil 19. None of the
52 sets an opening `sound` or overrides `sting_s`. The kind default has no acts.
All eight zero-time acts are lamps with a wait of at least 0.6 s. The other acts are
scheduled later. Anvil has chat and no acts in those files. Its machines listen separately to the
wake signal (`planet/planets/anvil/fun/anvil_fun.gd:107`), with ten data-driven shows
and nine scripted shows. The common player waits
three physics steps before processing the plan (`planet/sites/wake/wake_moment.gd:38`,
`planet/sites/wake/wake_moment.gd:94-107`, `planet/sites/wake/wake_moment.gd:184-192`
and `planet/sites/wake/wake_moment.gd:235-245`).

## Levels and goals

| Moment | Sounds and timing | File and line | Proposal |
| --- | --- | --- | --- |
| Lumi levels | Raw `chime` and `sparkle` start together, with the sparkle 7 dB lower at the call. Each level in a multi-level grant repeats that pair in the loop. Each key has its own gap. The HUD listener just posts text. | `systems/lumi_level.gd:254-268`, `ui/hotbar.gd:215-225`, `ui/hud.gd:125-127`, `data/sound_files.json:164-167` and `data/sound_files.json:189-192` | Compare one level with and without the sparkle. The assets and levels differ, so this is a mix choice. |
| A hex promotion also levels Lumi | A nearby hex queues `sparkle` below level 4 or `chime` from 4, both ranked `chime`. Then its signal grants XP. If that crosses a threshold, the hotbar plays both raw effects. The queued copy can follow just 120 ms later, beyond the normal key gap. | `plants/hex_levels.gd:388-396` and `plants/hex_levels.gd:407-417`, `systems/lumi_level.gd:187`, `ui/hotbar.gd:224-225`, `autoload/Audio.gd:1169-1182` | Highest priority level check. Capture a promotion near Lumi with the queue clear. If the repeat is distracting, let a simultaneous Lumi level own the reward sound while keeping the hex visual. |
| A hex is restored or a cleaning milestone lands | Restoration's `level_up` is a turn. The raw restoration `chime` requires manual planting, disabled here. On a clean, `hex_done` is direct. The `hex_clean` turn and a milestone `fanfare` compete. First and later fanfares have disjoint counts. | `plants/garden.gd:644-648`, `plants/auto_grow.gd:33-45`, `data/plants.json:3`, `scenes/slice_orbit.gd:571-575` and `scenes/slice_orbit.gd:595-607`, `art/feel_fx.gd:80`, `audio/music_hooks.gd:74-92` | Keep the short local feedback and the milestone. A restoration is a separate event from Lumi levelling. |
| A normal goal pays | `coin` then a `chime` request. The coin clears a pending chime and blocks chime-rank requests for 0.5 s. The panel's raw `ding` returns early on the driven timeline. The goal branch returns before the story-step chime. | `story/goals.gd:467-470`, `autoload/Audio.gd:467-470` and `autoload/Audio.gd:1074-1079`, `ui/goals_panel.gd:116-117` and `ui/goals_panel.gd:280-287`, `story/objectives.gd:1974-1976` and `story/objectives.gd:2070-2076` | Keep coin priority. A standalone undriven panel could still add its own ding. |
| Goal XP also levels Lumi | `coin` can start with the raw level `chime` and `sparkle`. Coin priority only affects turns. Quiet folded goals still emit completion and can grant XP. | `story/goals.gd:467-470`, `story/objectives.gd:2220-2230`, `systems/lumi_level.gd:197-203` and `systems/lumi_level.gd:258-266`, `ui/hotbar.gd:224-225` | Compare a goal just below and just above a level threshold. Preserve the level cue if the quieter receipt gets lost. |

## Playback checks left

Use `--sound-log` with an audio device. Match the request line to the played key,
drop and `[turn]` wait before counting a pair. Repeat the priority cases with an occupied
turn, then with music hushed. See `docs/AUDIO.md:200`, `autoload/Audio.gd:509` and
`autoload/Audio.gd:1189-1199`. Existing checks to run include `tests/test_audio_quality.gd:182-234`,
`tests/test_sound_mix.gd:128`, `tests/test_ui_sounds.gd:95` and `tests/test_wakes.gd:331`.
