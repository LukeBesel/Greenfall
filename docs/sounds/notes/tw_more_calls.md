# New sounds for team/tidewell-more

Lines are those of `origin/team/tidewell-more` at 788bfa8e3, files in `planet/planets/tidewell/`. Every new call is pitch 1.0 and 0 dB: the level is in the file. Needs `audio/sfx/tw_more/`, `data/sounds/tw_more.json` and, for the lamp, area `tw_wind`. Measured, not heard.

| file:line | today's call | new call | what it is |
|---|---|---|---|
| crane_play.gd:284 | `Audio.play("ding", 1.5, -8.0)` | `Audio.play("tw_mail_lens_lift")` | lens picked up |
| crane_play.gd:298 | `Audio.play("ding", 0.8, -3.0)` | `Audio.play("tw_mail_lens_set")` | lens set into the old light |
| crane_play.gd:299 | `Audio.play("tidewell_bell", 1.0, -8.0)` | (remove) | drop: 298 is the whole moment |
| crane_play.gd:366 | `Audio.play("clank", 0.9, -8.0)` | `Audio.play("tw_mail_crane_lever")` | sits down at the crane |
| crane_play.gd:486 | `Audio.play("clank", 1.0, -5.0)` | `Audio.play("tw_mail_hook")` | hook takes the load |
| crane_play.gd:508 | `Audio.play("thud", 0.8, -2.0)` | `Audio.play("tw_mail_set_down")` | load stands on the tower |
| grove_run.gd:372 | `Audio.play("sweep", 1.1, -3.0)` | `Audio.play("tw_grove_plant")` | a mangrove planted |
| grove_run.gd:387 | `Audio.play("ding", 0.7, -5.0)` | `Audio.play("tw_grove_grow")` | the islet's trees shoot up |
| grove_run.gd:397 | `Audio.play("thud", 1.1, -5.0)` | `Audio.play("tw_grove_find_wood")` | chair, sign |
| grove_run.gd:398 | `Audio.play("whoosh", 1.4, -8.0)` | `Audio.play("tw_grove_find_tin")` | kettle |
| grove_run.gd:399 | `Audio.play("sweep", 0.8, -3.0)` | `"turtle": Audio.play("tw_grove_turtle")` and `_: Audio.play("tw_grove_hat")` | turtle, hat: two sounds, so split the line |
| grove_run.gd:456 | `Audio.play("thud", 0.9, -4.0)` | `Audio.play("tw_grove_load")` | tray of seedlings aboard |
| grove_run.gd:460 | `Audio.play("gull", 1.0, -6.0)` | `Audio.play("tw_grove_hat")` | hat on its peg, one gull far off (inside the sound) |
| island_jobs.gd:399 | `Audio.play("pop", 0.8, -4.0)` | `Audio.play("tw_mail_haul_in")` | picks one thing up |
| island_jobs.gd:430 | `Audio.play("sweep", 1.0, -4.0)` | `Audio.play("tw_mail_haul_in")` | takes a load from the dock |
| island_jobs.gd:469 | `Audio.play("sweep", 0.7, -2.0)` | `Audio.play("tw_song_net_off")` | net lifted off |
| island_jobs.gd:471 | `Audio.play("ding", 0.7 + 0.05 * (_state()["done"] as Array).size(), -4.0)` | `Audio.play("tw_wind_flame_light")` | a lamp lit (sound is in area tw_wind) |
| island_jobs.gd:475 | `Audio.play("thud", 0.9, -4.0)` | `Audio.play("tw_mail_haul_in")` | freight set down |
| island_jobs.gd:477 | `Audio.play("sweep", 1.2, -3.0)` | `Audio.play("tw_grove_plant")` | kelp: wet leaves; nearest fit, no kelp recording |
| island_jobs.gd:500 | `Audio.play("sweep", 1.3, -4.0)` | `Audio.play("tw_mail_page")` | letter opened |
| mail_boat.gd:99 | `Audio.play("whoosh", 0.7, -8.0)` | `Audio.play("tw_mail_board")` | steps aboard |
| mail_boat.gd:218 | `Audio.play("sweep", 0.7, -16.0)` | `Audio.play("tw_mail_push")` | bow clears a patch, heard often |
| mail_run.gd:351 | `Audio.play("clank", 0.8, -6.0)` | `Audio.play("tw_mail_engine_start")` | engine starts |
| mail_run.gd:352 | `Audio.play("tidewell_bell", 1.25, -9.0)` | (remove) | drop: 351 is the whole moment |
| mail_run.gd:480 | `Audio.play("clank", 0.7, -8.0)` | `Audio.play("tw_mail_buoy_up")` | buoy comes upright |
| mail_run.gd:484 | `Audio.play("tidewell_bell", 0.9 + 0.05 * (k % 5), -5.0))` | `Audio.play("tw_mail_buoy_bell")` | its bell; the takes give the variety, no pitch steps |
| mail_run.gd:494 | `Audio.play("sweep", 0.8, -6.0)` | `Audio.play("tw_mail_haul")` | trash hauled in |
| mail_run.gd:501 | `Audio.play("thud", 1.2, -8.0)` | `Audio.play("tw_mail_haul_in")` | it lands on deck |
| mail_run.gd:522 | `Audio.play("clank", 1.3, -10.0)` | `Audio.play("tw_mail_post")` | mail into the box |
| mail_run.gd:524 | `Audio.play("tidewell_bell", 0.6, -2.0)` | `Audio.play("tw_mail_north_bell")` | last stop's bell |
| outer_play.gd:96 | `Audio.play("sweep", 1.3, -4.0)` | `Audio.play("tw_mail_page")` | notice opened |
| song_run.gd:447 | `Audio.play("sweep", 1.3, -4.0)` | `Audio.play("tw_mail_page")` | log page |
| song_run.gd:589 | `Audio.play("whoosh", 0.6, -10.0)` | `Audio.play("tw_song_shy")` | whale ducks away from the boat |
| song_run.gd:671 | `Audio.play("sweep", 0.7, -2.0)` | `Audio.play("tw_song_net_off")` | a net cut loose |
| song_run.gd:677 | `Audio.play("ding", 0.7, -5.0)` | `Audio.play("tw_song_free")` | the last net; starts with 671, so play 671 only when nets are left |
| song_run.gd:742 | `Audio.play("tidewell_bell", 0.8, -14.0)` | `Audio.play("tw_song_bell_wrap")` | wreck bell muffled |
| song_run.gd:743 | `Audio.play("sweep", 1.1, -4.0)` | (remove) | drop: 742 is the whole moment |
| song_run.gd:758 | `Audio.play_at("clank", at, 0.55, -3.0, 0.12, "", 30.0, 260.0)` | `Audio.play_at("tw_song_wreck_bell", at, 1.0, 0.0, 0.0, "", 30.0, 260.0)` | wreck bell clangs, every 2.3 s |
| song_run.gd:829 | `Audio.play("thud", 1.1, -6.0)` | `Audio.play("tw_song_log")` | log closed |
| tern_walk.gd:125 | `Audio.play("pop", 1.7, -6.0)` | `Audio.play("tw_mail_chicks")` | chicks set off |
| tern_walk.gd:215 | `Audio.play("pop", 1.9, -10.0)` | `Audio.play("tw_mail_chicks")` | peeps on the way; every 2.5 s is a repeated chirp, better every 8 to 14 s, random |
| tern_walk.gd:256 | `Audio.play("ding", 1.2 + 0.08 * k, -5.0)` | `Audio.play("tw_mail_chicks_home")` | chicks home |
| valve_play.gd:97 | `Audio.play("clank", 0.7, -4.0)` | `Audio.play("tw_mail_valve_stiff")` | wrong valve springs back |
| valve_play.gd:107 | `Audio.play("clank", 1.0, -4.0)` | `Audio.play("tw_mail_valve_turn")` | valve opens, water runs |
| valve_play.gd:108 | `Audio.play("sweep", 0.8, -4.0)` | (remove) | drop: 107 is the whole moment |

## The whale's own players

whale.gd plays through its two AudioStreamPlayer3D, with streams made in code (whale_song.gd). Take a recorded stream with `Audio.streams_of(name)` (an Array of takes; pick one at random) and type `_play`'s stream as AudioStream, for these are Ogg files. whale_song.gd is then not needed.

| file:line | today's call | new sound | what it is |
|---|---|---|---|
| whale.gd:134 | `_play(_voice, "song%d" % ..., lerpf(-18.0, 4.0, loud), 1.0)` | `tw_song_whale_near` when loud > 0.6, else `tw_song_whale_far`; volume_db 0.0, or keep a small ride such as `lerpf(-8.0, 0.0, loud)` so that louder still means nearer | its song |
| whale.gd:129 | `_play(_wet, "blow", 0.0, randf_range(0.92, 1.05))` | `tw_song_blow`, 0.0, 1.0 | its breath (a sea blowhole, see below) |
| whale.gd:195 | `_play(_wet, "splash", 5.0, 1.0)` | `tw_song_breach`, 0.0, 1.0 | falls back into the sea |
| whale.gd:123 `dive()` | none | `tw_song_dive`, once when `_down_to` goes from under 0.5 to 0.5 or more; not in `setup` (song_run.gd:185) and not on every frame (song_run.gd:552, 794 call it each frame) | goes under |

## Loops with no call yet

`Audio.loop(name, level)` each frame, level 0 stops it; the level is in the file, so full is 1.0.

| where | call |
|---|---|
| mail_boat.gd `_process`, while `aboard` | `Audio.loop("tw_mail_engine", 1.0)`, 0.0 after `leave()` |
| grove_run.gd, by a planted islet | `Audio.loop("tw_grove_air", level)` by distance |

`tw_song_blow` is a real sea blowhole (air pushed through water), not a whale: no CC0 recording of a whale's breath was found.
