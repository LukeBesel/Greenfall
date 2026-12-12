extends GutTest
## [finds] The discovery sounds (audio/find_sounds.gd): a treasure picked up (find), a rare find such
## as a CD (find_rare: the Greenfall motif's first notes), a CD jewel case opening (cd_case) and
## something set on a wooden shelf (shelf_set). The owner has heard reward sounds as too loud and
## the same chirp over and over: each has several takes, none peaks over the chime, none is clipped,
## and none leans on the bass a laptop drops.

const Quality := preload("res://tests/test_audio_quality.gd")
const TAKES: Dictionary = {"find": 3, "find_rare": 1, "cd_case": 3, "shelf_set": 3}


static func _peak(st: AudioStreamWAV) -> float:
	var pk: float = 0.0
	for v: float in Quality._pcm_of(st):
		pk = maxf(pk, absf(v))
	return pk


func test_each_find_sound_is_registered_with_takes() -> void:
	for snd: String in TAKES:
		var list: Array = Audio.streams_of(snd)
		assert_gte(list.size(), int(TAKES[snd]), "%s has %d+ takes" % [snd, TAKES[snd]])
		for st: Variant in list:
			assert_true(st is AudioStreamWAV, "%s is a built-in sound" % snd)


func test_takes_differ() -> void:
	for snd: String in TAKES:
		var list: Array = Audio.streams_of(snd)
		for i: int in list.size():
			for j: int in range(i + 1, list.size()):
				assert_ne((list[i] as AudioStreamWAV).data, (list[j] as AudioStreamWAV).data, "%s takes %d and %d differ" % [snd, i, j])


func test_peaks_sit_under_the_chime() -> void:
	var chime: float = 0.0
	for st: AudioStreamWAV in Audio.streams_of("chime"):
		chime = maxf(chime, _peak(st))
	assert_gt(chime, 0.0, "the chime was measured")
	for snd: String in TAKES:
		for st: AudioStreamWAV in Audio.streams_of(snd):
			var pk: float = _peak(st)
			assert_gt(pk, 0.01, "%s is not silent" % snd)
			assert_lte(pk, chime, "%s peaks at or under the chime (%.1f vs %.1f dBFS)" % [snd, linear_to_db(pk), linear_to_db(chime)])


func test_clean_and_light_on_bass() -> void:
	for snd: String in TAKES:
		for st: AudioStreamWAV in Audio.streams_of(snd):
			var pcm: PackedFloat32Array = Quality._pcm_of(st)
			var pd: Vector2 = Quality._peak_dc(pcm)
			assert_lt(absf(pd.y), 0.002, "%s has no DC" % snd)
			assert_lt(Quality._sub80(pcm), 0.02, "%s has almost nothing under 80 Hz" % snd)
			assert_lt(absf(pcm[0]) + absf(pcm[pcm.size() - 1]), 0.002, "%s starts and ends at rest (no click)" % snd)
			assert_lt(Quality._spikes_per_s(pcm), 10.0, "%s has no crackle" % snd)


func test_lengths_fit_their_moments() -> void:
	for st: AudioStreamWAV in Audio.streams_of("find"):
		assert_between(st.get_length(), 0.6, 0.9, "a treasure's find is a short figure")
	for st: AudioStreamWAV in Audio.streams_of("find_rare"):
		assert_between(st.get_length(), 1.3, 1.8, "a rare find is about 1.5 s")
	for snd: String in ["cd_case", "shelf_set"]:
		for st: AudioStreamWAV in Audio.streams_of(snd):
			assert_lt(st.get_length(), 0.35, "%s is a small handling sound" % snd)


func test_buses_and_voices_from_data() -> void:
	assert_eq(SoundCfg.bus_of("find"), "Jingles", "a find follows the Reward sounds slider")
	assert_eq(SoundCfg.bus_of("find_rare"), "Jingles")
	assert_eq(SoundCfg.bus_of("cd_case"), "UI", "handling sounds follow the Interface slider")
	assert_eq(SoundCfg.bus_of("shelf_set"), "UI")
	assert_eq(SoundCfg.max_voices("find_rare"), 1, "never two rare finds on top of each other")
