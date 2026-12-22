extends GutTest
## Junk is heard as what it is: every material and junk type has its own sound, Audio.pile() and
## Audio.pile_slump() work headless, voices are limited, and the sliders survive a restart.

const Materials := preload("res://audio/material_synth.gd")


func before_each() -> void:
	_quiet()


func after_all() -> void:
	_quiet()


func _quiet() -> void:
	for p: AudioStreamPlayer in Audio._pile_players:
		p.stop()
	Audio._last_play.clear()
	Audio._pile_last_s = -100.0


func _playing() -> Array[AudioStreamPlayer]:
	var out: Array[AudioStreamPlayer] = []
	for p: AudioStreamPlayer in Audio._pile_players:
		if p.playing:
			out.append(p)
	return out


func test_every_material_has_its_own_sounds() -> void:
	var seen: Dictionary = {}
	for m: String in Materials.MATERIALS:
		var list: Array = Audio.streams_of(Audio.material_sound(m))
		assert_eq(Audio.material_sound(m), "mat_" + m)
		assert_eq(list.size(), Materials.TAKES, "%s has several takes" % m)
		for w: AudioStreamWAV in list:
			assert_false(seen.has(w.data), "%s: no take is another's" % m)
			seen[w.data] = true


func test_every_junk_type_and_alias_maps_to_a_material() -> void:
	for id: String in Economy.junk_types:
		if id.begins_with("_"):
			continue
		assert_eq(Audio.material_sound(id), "mat_" + id, "junk type %s" % id)
	assert_eq(Audio.material_sound("cardboard"), "mat_paper")
	assert_eq(Audio.material_sound("Bags"), "mat_cloth")
	var aliases: Dictionary = SoundCfg.cfg()["junk"]["aliases"]
	for a: String in aliases:
		assert_has(Materials.MATERIALS, str(aliases[a]), "alias %s" % a)
	assert_eq(Audio.material_sound("nonsense"), "mat_plastic")


func test_takes_are_level_with_each_other_and_do_not_clip() -> void:
	for m: String in Materials.MATERIALS:
		for b: PackedFloat32Array in Materials.takes("mat_" + m):
			var peak: float = 0.0
			for x: float in b:
				peak = maxf(peak, absf(x))
			assert_lt(linear_to_db(peak), Materials.PEAK_DB + 0.01, "%s peak" % m)
			assert_almost_eq(linear_to_db(Materials.loudest_rms(b)), float(Materials.RMS_DB[m]), 2.0, "%s loudness" % m)


func test_pile_plays_and_bigger_is_lower_and_louder() -> void:
	Audio.pile("metal", 0.0, Vector3.ZERO)
	var small: AudioStreamPlayer = _playing()[0]
	var small_pitch: float = small.pitch_scale
	var small_db: float = small.volume_db
	assert_true(small.stream in Audio.streams_of("mat_metal"))
	_quiet()
	Audio.pile("metal", 1.0, Vector3.ZERO)
	var big: AudioStreamPlayer = _playing()[0]
	assert_lt(big.pitch_scale, small_pitch)
	assert_gt(big.volume_db, small_db)


func test_pile_slump_plays_and_odd_input_is_safe() -> void:
	Audio.pile_slump(0.6, Vector3.ZERO)
	assert_eq(_playing().size(), 1)
	assert_true(_playing()[0].stream in Audio.streams_of("pile_slump"))
	_quiet()
	Audio.pile("", NAN, Vector3.ZERO)
	Audio.pile("glass", 5.0, Vector3(NAN, 0, 0))
	Audio.pile_slump(-1.0, Vector3.INF)
	assert_eq(_playing().size(), 1, "a place that is not a place is ignored")


func test_a_whole_heap_at_once_stays_a_few_voices() -> void:
	var t0: float = Audio.game_t
	for i: int in 300:
		Audio.game_t += 0.01
		Audio.pile(Materials.MATERIALS[i % Materials.MATERIALS.size()], 0.5, Vector3.ZERO)
		Audio.pile_slump(0.5, Vector3.ZERO)
	var most: int = int(SoundCfg.cfg()["junk"]["voices"])
	assert_eq(Audio._pile_players.size(), most)
	assert_lte(Audio.junk_voices(), most)
	var slumps: int = 0
	for p: AudioStreamPlayer in _playing():
		if p.stream in Audio.streams_of("pile_slump"):
			slumps += 1
	assert_lte(slumps, 2)
	Audio.game_t = t0


func test_one_material_at_most_twice_at_once() -> void:
	var t0: float = Audio.game_t
	for i: int in 20:
		Audio.game_t += 0.2
		Audio.pile("glass", 0.5, Vector3.ZERO)
	assert_eq(Audio.junk_voices(), 2)
	Audio.game_t = t0


func test_the_scoop_sounds_like_the_material() -> void:
	assert_lte(SoundCfg.sound_db("clink", "scoop"), SoundCfg.OFF_DB, "the old one-clink-fits-all is off")
	EventBus.junk_scooped.emit("paper", Vector3.ZERO)
	assert_eq(_playing().size(), 1)
	assert_true(_playing()[0].stream in Audio.streams_of("mat_paper"))


func test_volume_sliders_persist() -> void:
	var names: Array[String] = ["master_volume", "music_volume", "ambience_volume", "sfx_volume", "ui_volume", "jingle_volume"]
	var was: Array[float] = []
	for n: String in names:
		was.append(float(Settings.get(n)))
	for i: int in names.size():
		Settings.set(names[i], 0.11 + 0.1 * i)
	Settings.save_settings()
	for n: String in names:
		Settings.set(n, 1.0)
	Settings.load_settings()
	for i: int in names.size():
		assert_almost_eq(float(Settings.get(names[i])), 0.11 + 0.1 * i, 0.001, names[i])
	for i: int in names.size():
		Settings.set(names[i], was[i])
	Settings.save_settings()
	Audio.apply_volumes()


func test_every_trash_pile_sound_is_a_material_of_its_own() -> void:
	var path: String = "res://data/trash_piles.json"
	if not FileAccess.file_exists(path):
		pass_test("no trash piles in this build")
		return
	var found: RegEx = RegEx.create_from_string('"sound"\\s*:\\s*"([^"]*)"')
	for m: RegExMatch in found.search_all(FileAccess.get_file_as_string(path)):
		var name: String = m.get_string(1)
		assert_eq(Audio.material_sound(name), "mat_" + name, "trash_piles.json sound %s" % name)
	pass_test("checked")
