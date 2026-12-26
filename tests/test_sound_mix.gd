extends GutTest
## [v6sound] The mix is data (data/sound.json): one bus and one Settings slider each for music,
## ambience, effects and interface sounds; per-sound bus, trim and shortest gap; per-planet score
## theme and ambience bed, the same shape for every planet.

var _vol: Array = []


func before_each() -> void:
	# A world closed mid-line by an earlier test: the music takes about a second to come back up.
	Audio._duck_until_us = 0
	Audio._duck = 0.0
	Audio.apply_volumes()
	_vol = [Settings.master_volume, Settings.music_volume, Settings.ambience_volume, Settings.sfx_volume, Settings.ui_volume, Settings.jingle_volume,
		Settings.voice_volume, Settings.robot_volume, Settings.songs_volume]


func after_each() -> void:
	Settings.master_volume = _vol[0]
	Settings.music_volume = _vol[1]
	Settings.ambience_volume = _vol[2]
	Settings.sfx_volume = _vol[3]
	Settings.ui_volume = _vol[4]
	Settings.jingle_volume = _vol[5]
	Settings.voice_volume = _vol[6]
	Settings.robot_volume = _vol[7]
	Settings.songs_volume = _vol[8]
	Audio.apply_volumes()
	SoundCfg._cfg = {}
	Audio.set_planet_theme("verdance")


func test_every_group_has_a_bus_and_a_slider() -> void:
	for bus: String in SoundCfg.BUSES:
		var idx: int = AudioServer.get_bus_index(bus)
		assert_gt(idx, 0, "%s bus exists" % bus)
		assert_eq(str(AudioServer.get_bus_send(idx)), "Master", "%s goes straight to Master (its own slider)" % bus)
	var sliders: Dictionary = {"Music": "music_volume", "Songs": "songs_volume", "Voices": "voice_volume", "Robots": "robot_volume", "Jukebox": "music_volume", "Ambience": "ambience_volume", "SFX": "sfx_volume", "UI": "ui_volume", "Jingles": "jingle_volume"}
	for bus: String in sliders:
		var idx: int = AudioServer.get_bus_index(bus)
		Settings.set(str(sliders[bus]), 0.0)
		Audio.apply_volumes()
		assert_true(AudioServer.is_bus_mute(idx), "%s slider at 0 mutes its bus" % bus)
		Settings.set(str(sliders[bus]), 1.0)
		Audio.apply_volumes()
		assert_false(AudioServer.is_bus_mute(idx))
		assert_almost_eq(AudioServer.get_bus_volume_db(idx), SoundCfg.bus_trim_db(bus), 0.01, "%s slider at full: the bus trim" % bus)
		Settings.set(str(sliders[bus]), 0.5)
		Audio.apply_volumes()
		assert_almost_eq(AudioServer.get_bus_volume_db(idx), linear_to_db(0.5) + SoundCfg.bus_trim_db(bus), 0.01)
		for other: String in sliders:
			if sliders[other] != sliders[bus]:
				assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index(other)), "%s does not touch %s" % [bus, other])


func test_slider_defaults_come_from_data() -> void:
	for k: String in ["master", "music", "ambience", "sfx", "ui", "jingles"]:
		assert_true((SoundCfg.cfg()["volumes"] as Dictionary).has(k), "volumes.%s" % k)
		assert_between(SoundCfg.volume_default(k, -1.0), 0.0, 1.0)
	assert_lt(SoundCfg.volume_default("music", 1.0), SoundCfg.volume_default("sfx", 0.0), "music starts under the effects")
	# [v10snd] owner: "too much ambient noise like wind and birds", "sounds when i get an upgrade are just so loud"
	assert_lte(SoundCfg.volume_default("ambience", 1.0), 0.5, "wind and animals start low")
	assert_lt(SoundCfg.volume_default("jingles", 1.0), SoundCfg.volume_default("sfx", 0.0), "reward sounds start under the effects slider")
	for snd: String in ["fanfare", "chime", "buy", "ding", "coin", "sparkle"]:
		assert_eq(SoundCfg.bus_of(snd), "Jingles", "%s follows the Reward sounds slider" % snd)
	for snd: String in ["fanfare", "chime", "buy"]:
		assert_lte(SoundCfg.sound_db(snd), -5.0, "%s is trimmed down" % snd)
	assert_eq(str(Audio._music.get("sting_bus")), "Jingles", "the score's stingers follow it too")


func _player_of(sound: String) -> AudioStreamPlayer:
	var k: int = (Audio._next_player + Audio._players.size() - 1) % Audio._players.size()
	var p: AudioStreamPlayer = Audio._players[k]
	return p if p.stream in Audio.streams_of(sound) else null


func test_sounds_play_on_the_bus_the_data_names() -> void:
	for p: AudioStreamPlayer in Audio._players:
		p.stop()  # a sound left from the test before takes a player, and _player_of then looks at the wrong one
	Audio._last_play.clear()  # a test just before may have clicked too
	Audio.play("click")
	assert_eq(str(_player_of("click").bus), "UI", "menu clicks follow the Interface slider")
	Audio.play("pop")
	assert_eq(str(_player_of("pop").bus), "SFX")
	FaunaSounds.ensure()
	Audio.play("song")
	assert_eq(str(_player_of("song").bus), "Ambience", "birdsong follows the Ambience slider")
	(SoundCfg.cfg()["sound_db"] as Dictionary)["pop"] = -5.0
	Audio._last_play.clear()  # the default min gap would drop a second pop in the same frame
	Audio.play("pop", 1.0, -2.0)
	assert_almost_eq(_player_of("pop").volume_db, -7.0, 0.01, "a sound's own trim is added")
	(SoundCfg.cfg()["sound_db"] as Dictionary).erase("pop")


func test_a_tag_trims_gaps_and_mutes_a_sound_in_one_place() -> void:
	var trims: Dictionary = SoundCfg.cfg()["sound_db"]
	var gaps: Dictionary = SoundCfg.cfg()["min_gap_s"]
	trims["test:pop"] = -6.0
	gaps["test:pop"] = 5.0
	trims["hush:pop"] = SoundCfg.OFF_DB
	Audio._last_play.clear()
	Audio.play("pop", 1.0, 0.0, 0.0, "test")
	assert_almost_eq(_player_of("pop").volume_db, -6.0, 0.01, "tag:sound trims only the tagged play")
	var k: int = Audio._next_player
	Audio.play("pop", 1.0, 0.0, 0.0, "test")
	assert_eq(Audio._next_player, k, "the tagged sound keeps its own gap")
	Audio.play("pop", 1.0, 0.0, 0.0, "hush")
	assert_eq(Audio._next_player, k, "a trim at OFF_DB mutes it")
	Audio.play("pop")
	assert_ne(Audio._next_player, k, "the same sound untagged is not held back by the tag's gap")
	assert_almost_eq(_player_of("pop").volume_db, SoundCfg.sound_db("pop"), 0.01, "nor trimmed (only its own shipped trim)")
	trims.erase("test:pop")
	trims.erase("hush:pop")
	gaps.erase("test:pop")


func test_shipped_tag_rules_name_real_sounds() -> void:
	FaunaSounds.ensure()  # the wildlife's calls are registered when the fauna sets up, not at boot
	FaunaNativeSounds.ensure()  # [wildlife] Verdance's own animals (fauna/fauna_native_sounds.gd)
	for d: String in ["sound_db", "min_gap_s"]:
		for key: String in (SoundCfg.cfg()[d] as Dictionary):
			if key.begins_with("_"):
				continue
			var snd: String = key.get_slice(":", key.get_slice_count(":") - 1)
			assert_true(Audio.has_sound(snd), "%s.%s names a sound that exists" % [d, key])


func test_min_gap_drops_a_sound_that_comes_too_soon() -> void:
	(SoundCfg.cfg()["min_gap_s"] as Dictionary)["pop"] = 4.0
	Audio._last_play.erase("pop")
	var t0: float = Audio.game_t
	Audio.play("pop")
	var k: int = Audio._next_player
	Audio.play("pop")
	Audio.play("pop")
	assert_eq(Audio._next_player, k, "the same sound again at once: dropped")
	Audio.play("thud")
	assert_ne(Audio._next_player, k, "other sounds are not held back")
	k = Audio._next_player
	Audio.game_t = t0 + 4.1
	Audio.play("pop")
	assert_ne(Audio._next_player, k, "after the gap it plays again")
	Audio.game_t = t0


func test_every_planet_has_the_same_sound_block() -> void:
	for p: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		var d: Dictionary = SoundCfg.planet(p)
		assert_true(Audio.PlanetThemes.has(SoundCfg.theme_of(p)), "%s names a score theme" % p)
		var bed: Dictionary = d.get("ambience", {})
		assert_true(bed.get("loops") is Dictionary and bed.get("events") is Array and bed.has("level_db"), "%s has an ambience bed block" % p)
		for e: Array in bed["events"]:
			assert_eq(e.size(), 8, "%s event row %s" % [p, str(e[0])])
			assert_gte(float(e[1]), 4.0, "%s %s: an ambience event never comes round faster than every 4 s" % [p, str(e[0])])
		assert_true(Tunes.cfg()["planets"].has(p), "%s has a playlist block too" % p)


func test_a_new_planet_can_borrow_a_score_and_keep_its_own_songs_and_bed() -> void:
	(SoundCfg.cfg()["planets"] as Dictionary)["nova"] = {"theme": "rime",
		"ambience": {"level_db": -2.0, "loops": {"water": [0.5, 1.0]}, "events": []}}
	assert_true(Audio.set_planet_theme("nova"))
	assert_eq(Audio.get_planet_id(), "nova", "songs, rules and ambience are looked up by the planet")
	assert_eq(Audio.get_planet_theme(), "rime", "the score is the borrowed one")
	assert_eq(str(Audio._ambience.planet), "nova")
	assert_true((Audio._ambience.active_loops() as Array).has("water"))
	assert_false(Audio.set_planet_theme("nowhere"), "an unknown planet is ignored")
	assert_eq(Audio.get_planet_id(), "nova")
	assert_true(Audio.set_planet_theme("verdance"))
	assert_eq((Audio._ambience.active_loops() as Array).size(), 0, "Verdance's planet bed is empty: wildlife and town life are its bed")


## Yard machines are heard from where they stand (Audio.play_machine): full level near the
## camera, softer with distance, silent past 60 m. They played at one level wherever Lumi was.
func test_a_machine_far_away_is_not_heard() -> void:
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.make_current()
	var machine := Node3D.new()
	add_child_autofree(machine)
	var before: int = Audio._voices_of(Audio.streams_of("clunk"))
	machine.global_position = cam.global_position + Vector3(Audio.MACHINE_FAR_M + 40.0, 0, 0)
	Audio.game_t += 10.0
	Audio.play_machine("clunk", machine, 1.0, -4.0)
	assert_eq(Audio._voices_of(Audio.streams_of("clunk")), before, "a machine 100 m away: nothing")
	machine.global_position = cam.global_position + Vector3(5.0, 0, 0)
	Audio.game_t += 10.0
	Audio.play_machine("clunk", machine, 1.0, -4.0)
	assert_gt(Audio._voices_of(Audio.streams_of("clunk")), before, "the same machine beside Lumi is heard")
	for f: String in ["depot", "auto_baler", "recycler", "conveyor"]:
		var code: String = FileAccess.get_file_as_string("res://automation/%s.gd" % f)
		assert_false(code.contains("Audio.play(\"clunk\"") or code.contains("Audio.play(\"thud\""), "%s plays its knocks from where it stands" % f)


func test_the_band_ding_is_muted_and_the_ding_is_soft_and_varied() -> void:
	assert_lte(SoundCfg.sound_db("ding", "band"), -60.0, "the chest entering its band no longer dings: the bale itself rewards")
	assert_lte(SoundCfg.sound_db("ding"), -4.0)
	assert_gte(SoundCfg.pitch_spread("ding"), 0.05)
	assert_gte(float(SoundCfg.soften("ding")[0]), 30.0, "softer when it comes again within half a minute")


func test_title_focus_sound_follows_the_interface_slider() -> void:
	assert_true(Audio.has_sound("focus"))
	assert_eq(SoundCfg.bus_of("focus"), "UI", "moving over a title button is an Interface sound")
	for f: String in ["main_menu", "profile_picker", "world_picker"]:
		var code: String = FileAccess.get_file_as_string("res://ui/%s.gd" % f)
		assert_true(code.contains("Audio.play(\"focus\""), "%s plays it on focus" % f)
