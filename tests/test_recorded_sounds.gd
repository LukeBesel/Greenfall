extends GutTest
## The recorded effects: every file in data/sound_files.json loads and is what the game plays, and
## the trash pickup keeps the synthesized layers Lucas likes (22 Dec 2026).

var _data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sound_files.json"))


func test_every_file_is_there_and_is_what_plays() -> void:
	var files: Dictionary = _data["sounds"]
	assert_gt(files.size(), 40)
	for sound: String in files:
		var takes: Array = Audio.streams_of(sound)
		assert_eq(takes.size(), (files[sound] as Array).size(), sound)
		for k: int in takes.size():
			assert_eq((takes[k] as AudioStream).resource_path, "res://audio/sfx/" + str(files[sound][k]))


func test_no_file_is_left_over() -> void:
	var used: Array = []
	for sound: String in _data["sounds"]:
		used.append_array(_data["sounds"][sound])
	for file: String in ResourceLoader.list_directory("res://audio/sfx"):
		if not file.ends_with("/"):  # the folders are the areas' (test_area_sounds.gd)
			assert_has(used, file)


func test_the_scoop_keeps_its_own_sounds() -> void:
	for sound: String in ["whoosh", "servo", "sparkle"]:
		var kept: Array = Audio.streams_of("scoop:" + sound)
		assert_gt(kept.size(), 0, sound)
		for stream: AudioStream in kept:
			assert_eq(stream.resource_path, "", "%s is the synthesized one" % sound)
	for sound: String in ["clink", "pop", "bin_spill", "hex_done", "mat_metal", "mat_paper", "pile_slump"]:
		assert_false((_data["sounds"] as Dictionary).has(sound), "%s stays as it was" % sound)


func test_the_film_only_asks_for_sounds_that_exist() -> void:
	var film: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/intro_shots.json"))
	for shot: Dictionary in film["shots"]:
		for x: Array in shot.get("sfx", []):
			assert_true(Audio.has_sound(str(x[1])), "%s in %s" % [x[1], shot["id"]])


## [finish-sounds] Rime's finish moment (the ice opens): its five recorded sounds are there to play,
## and the open-water lapping loops on.
func test_rimes_finish_moment_has_its_sounds() -> void:
	for sound: String in ["ice_groan", "ice_crack", "steam_breath", "aurora_shimmer", "lake_lap"]:
		assert_true(Audio.has_sound(sound), sound)
	assert_between((Audio.streams_of("ice_crack")[0] as AudioStream).get_length(), 8.0, 10.0, "the crack runs from 2 to 11 s")
	var lap: AudioStreamWAV = Audio.streams_of("lake_lap")[0]
	assert_eq(lap.loop_mode, AudioStreamWAV.LOOP_FORWARD, "the lapping loops on")


## [finish-sounds] Ochre's finish film (water comes back to the pit): one recorded sound per shot.
func test_ochres_finish_film_has_its_sounds() -> void:
	for sound: String in ["ochre_seep", "ochre_well", "ochre_fall", "ochre_stream", "ochre_pond", "ochre_pump", "ochre_glint", "ochre_swell"]:
		assert_true(Audio.has_sound(sound), sound)
		assert_between((Audio.streams_of(sound)[0] as AudioStream).get_length(), 2.0, 7.5, "%s fits its shot" % sound)


## [finish-sounds] Anvil's finish moment (the last furnace goes out): the furnace is quiet by 12 s,
## and nothing runs past the 30 s of the moment when it starts at its cue.
func test_anvils_finish_moment_has_its_sounds() -> void:
	var starts: Dictionary = {"anvil_furnace": 0.0, "anvil_pour": 0.8, "anvil_quench": 8.4, "anvil_cooling": 10.0,
		"anvil_shoots": 11.0, "anvil_air": 14.5, "anvil_birds": 17.0, "anvil_ring": 20.5}
	for sound: String in starts:
		assert_true(Audio.has_sound(sound), sound)
		assert_lt(float(starts[sound]) + (Audio.streams_of(sound)[0] as AudioStream).get_length(), 30.0, sound)
	assert_between((Audio.streams_of("anvil_furnace")[0] as AudioStream).get_length(), 11.0, 13.0, "the roar is gone by about 12 s")


## [finish-sounds] Tidewell's finish film (the tide comes in clean), 34 s.
func test_tidewells_finish_film_has_its_sounds() -> void:
	var starts: Dictionary = {"tidewell_still": 0.0, "tidewell_tide": 6.6, "tidewell_reef": 14.6, "tidewell_fish": 16.2,
		"tidewell_bell": 22.9, "tidewell_lamps": 23.3, "tidewell_watch": 26.9}
	for sound: String in starts:
		assert_true(Audio.has_sound(sound), sound)
		assert_lt(float(starts[sound]) + (Audio.streams_of(sound)[0] as AudioStream).get_length(), 34.0, sound)
