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


## A film, the soup's pump and Engine Nine's tank play the lapping water once: it is a loop, and ran on until the game closed.
## (At a pitch of 4 its 12 seconds last 3.)
func test_a_loop_played_as_a_single_sound_comes_to_an_end() -> void:
	var lap: AudioStream = Audio.streams_of("lake_lap")[0]
	Audio.film_cue("lake_lap", 4.0, -10.0)
	for i: int in 2:
		await wait_seconds(0.2)  # the same sound twice in one moment is dropped
		Audio.play("lake_lap", 4.0, -10.0)
	assert_eq(_sounding(lap), 3, "all three are heard")
	await wait_seconds(4.5)
	assert_eq(_sounding(lap), 0, "and are over once they have played through")


## The player may have a new sound by then: that one is not cut off.
func test_the_end_of_a_loop_leaves_the_next_sound_alone() -> void:
	var lap: AudioStream = Audio.streams_of("lake_lap")[0]
	Audio.play("lake_lap", 4.0, -10.0)
	var p: AudioStreamPlayer = null
	for q: AudioStreamPlayer in Audio._players:
		if q.playing and q.stream == lap:
			p = q
	assert_not_null(p)
	if p == null:
		return
	p.stop()
	Audio._next_player = Audio._players.find(p)
	Audio.play("ice_crack", 1.0, -12.0, 0.0)
	assert_ne(p.stream, lap, "the player has the next sound")
	await wait_seconds(4.0)
	assert_true(p.playing, "which plays to its own end")
	assert_gt(p.volume_db, -40.0, "at its own level")
	p.stop()


func _sounding(stream: AudioStream) -> int:
	var n: int = 0
	for p: AudioStreamPlayer in Audio._players:
		if p.playing and p.stream == stream:
			n += 1
	return n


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


## [finish-sounds] Tidewell's finish film (the tide comes in clean), 46.5 s.
func test_tidewells_finish_film_has_its_sounds() -> void:
	var starts: Dictionary = {"tidewell_still": 0.0, "tidewell_tide": 6.6, "tidewell_reef": 17.4, "tidewell_fish": 19.2,
		"tidewell_bell": 32.0, "tidewell_lamps": 32.6, "tidewell_watch": 39.2}
	for sound: String in starts:
		assert_true(Audio.has_sound(sound), sound)
		assert_lt(float(starts[sound]) + (Audio.streams_of(sound)[0] as AudioStream).get_length(), 46.5, sound)


## Rime's story chapters (the shared ice): every sound is there at the length it was asked for.
func test_rimes_chapters_have_their_sounds() -> void:
	var want: Dictionary = {"ice_ring": [3, 0.5, 2.0], "ice_sing": [3, 3.0, 7.0], "lake_crack": [3, 1.5, 4.0], "ice_turn": [3, 0.1, 0.6],
		"ice_thaw": [2, 2.0, 4.0], "ice_push": [2, 0.4, 0.9], "ice_stop": [3, 0.4, 1.0], "camp_bell": [2, 2.0, 4.0], "lamp_on": [2, 0.1, 1.0],
		"ice_slide": [1, 2.0, 4.0], "skate_glide": [1, 3.0, 6.0]}
	for sound: String in want:
		var takes: Array = Audio.streams_of(sound)
		assert_eq(takes.size(), int(want[sound][0]), sound)
		for take: AudioStream in takes:
			assert_between(take.get_length(), float(want[sound][1]), float(want[sound][2]), sound)


## A recorded loop plays on through Audio.loop, also as an OGG, and level 1 is the level in its file.
func test_recorded_loops_run_on() -> void:
	for sound: String in ["ice_slide", "skate_glide"]:
		var stream: AudioStreamOggVorbis = Audio.streams_of(sound)[0]
		assert_true(stream.loop, "%s loops" % sound)
		Audio.loop(sound, 1.0)
		var p: AudioStreamPlayer = Audio._loop_players[sound]
		assert_eq(p.stream, stream, sound)
		assert_true(p.playing, sound)
		assert_almost_eq(p.volume_db, 0.0, 0.01, sound)
		Audio.loop(sound, 0.5)
		assert_almost_eq(p.volume_db, linear_to_db(0.5), 0.01, sound)
		Audio.loop(sound, 0.0)
		assert_false(p.playing, "%s stops" % sound)
	for sound: String in ["ice_ring", "camp_bell"]:
		assert_false((Audio.streams_of(sound)[0] as AudioStreamOggVorbis).loop, "%s plays once" % sound)


## The end of a loop meets its start: the jump over the seam is no bigger than between any two samples.
func test_recorded_loops_have_no_bump() -> void:
	for sound: String in ["ice_slide", "skate_glide"]:
		var stream: AudioStreamOggVorbis = Audio.streams_of(sound)[0]
		var rate: float = AudioServer.get_mix_rate()
		var playback: AudioStreamPlayback = stream.instantiate_playback()
		playback.start()
		var n: int = int(stream.get_length() * rate)
		var x: PackedVector2Array = playback.mix_audio(1.0, n * 2)
		assert_eq(x.size(), n * 2, sound)
		var most: float = 0.0
		var seam: float = 0.0
		for i: int in range(1, x.size()):
			var step: float = absf(x[i].x - x[i - 1].x)
			if absi(i - n) < 600:
				seam = maxf(seam, step)
			else:
				most = maxf(most, step)
		assert_gt(most, 0.0, "%s sounds" % sound)
		assert_lt(seam, most * 1.05, "%s joins itself" % sound)
		var before: float = _rms(x, n - 4410, n)
		assert_between(_rms(x, n, n + 4410) / before, 0.6, 1.6, "%s keeps its level over the seam" % sound)


func _rms(x: PackedVector2Array, from: int, to: int) -> float:
	var sum: float = 0.0
	for i: int in range(from, to):
		sum += x[i].x * x[i].x
	return sqrt(sum / (to - from))
