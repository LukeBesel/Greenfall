extends GutTest
## The healing score (audio/heal_score.gd): one slow phrase in the quiet between songs, by how
## clean the ground round Lumi is. The rules that keep it rare and out of the way, what each stage
## plays, and its measured level (nobody can listen where this runs).

const OK: Dictionary = {"enabled": true, "context": "play", "first_cd": true, "radio": "", "song": "", "moment": "",
	"scratch": "", "hushed": false, "paused": false, "film": false, "mood": "explore", "loading": false,
	"duck": 0.0, "song_in": 9999.0, "dirty": 0.0, "green": 0.6, "night": false}

var _cfg: Dictionary
var _rng: RandomNumberGenerator


func before_each() -> void:
	_cfg = HealScore.load_cfg()
	_rng = RandomNumberGenerator.new()
	_rng.seed = 5


func _with(over: Dictionary) -> Dictionary:
	var s: Dictionary = OK.duplicate()
	s.merge(over, true)
	return s


func _node() -> HealScore:
	var h := HealScore.new()
	h.manual = true
	add_child_autofree(h)
	h.setup(null)
	return h


func _midi(ph: Dictionary, inst: String = "piano") -> Array:
	var out: Array = []
	for nt: Array in ph["notes"]:
		if str(nt[3]) == inst:
			out.append(int(nt[1]))
	return out


func test_the_stage_follows_the_ground() -> void:
	assert_eq(HealScore.stage_of(0.9, 0.0, _cfg), 0, "junk all round: waste")
	assert_eq(HealScore.stage_of(0.9, 0.8, _cfg), 0, "junk wins over a green patch")
	assert_eq(HealScore.stage_of(0.2, 0.0, _cfg), 1, "clean and bare: cleared")
	assert_eq(HealScore.stage_of(0.1, 0.2, _cfg), 2, "some green: sprouting")
	assert_eq(HealScore.stage_of(0.0, 0.7, _cfg), 3, "grown over: green")


func test_waste_has_no_tune_only_a_bare_fifth() -> void:
	var ph: Dictionary = HealScore.phrase(0, 0, 0, false, _rng, _cfg)
	assert_eq((ph["notes"] as Array).size(), 0, "no tune over junk")
	var pads: Array = ph["pads"]
	assert_eq(pads.size(), 2)
	assert_eq(int(pads[1][0]) - int(pads[0][0]), 7, "an open fifth: neither major nor minor")


func test_cleared_ground_asks_the_tunes_first_two_notes() -> void:
	for count: int in 4:
		var ph: Dictionary = HealScore.phrase(1, count, 3, false, _rng, _cfg)
		assert_eq(_midi(ph), [69, 74], "A then D: the rising fourth that opens the Greenfall tune")
		assert_eq((ph["pads"] as Array).size(), 3)


func test_sprouting_phrases_carry_the_tune_on_from_where_it_stopped() -> void:
	var heard: Array = []
	var cursor: int = 0
	for count: int in 4:
		var ph: Dictionary = HealScore.phrase(2, count, cursor, false, _rng, _cfg)
		var got: Array = _midi(ph)
		assert_between(got.size(), 2, 4, "a few notes, not the whole line")
		heard.append_array(got)
		cursor = int(ph["cursor"])
	var whole: Array = []
	for n: Array in HealScore.TUNE + HealScore.ANSWER:
		whole.append(HealScore.TONIC + int(n[1]))
	assert_eq(heard.slice(0, whole.size()), whole, "four phrases in a row spell the tune and its answer, in order")


func test_green_ground_plays_a_whole_line_with_a_bell_on_its_last_note() -> void:
	var a: Dictionary = HealScore.phrase(3, 0, 0, false, _rng, _cfg)
	var b: Dictionary = HealScore.phrase(3, 1, 0, false, _rng, _cfg)
	assert_eq(_midi(a).size(), HealScore.TUNE.size())
	assert_eq(_midi(b).size(), HealScore.ANSWER.size(), "the answer follows the tune")
	assert_eq(_midi(a, "bell"), [int(_midi(a)[-1]) + 12], "one bell, an octave over the last note")
	assert_eq((a["pads"] as Array).size(), 4)


func test_no_two_phrases_are_played_the_same() -> void:
	var a: Dictionary = HealScore.phrase(3, 0, 0, false, _rng, _cfg)
	var b: Dictionary = HealScore.phrase(3, 2, 0, false, _rng, _cfg)
	assert_eq(_midi(a), _midi(b), "the same notes")
	var same: int = 0
	for i: int in range(1, (a["notes"] as Array).size()):
		if is_equal_approx(float(a["notes"][i][0]), float(b["notes"][i][0])) and is_equal_approx(float(a["notes"][i][2]), float(b["notes"][i][2])):
			same += 1
	assert_eq(same, 0, "but never the same timing and touch")
	assert_ne(a["pads"], b["pads"], "and the chord under them turns")
	for i: int in range(1, (a["notes"] as Array).size() - 1):
		assert_lt(absf(float(a["notes"][i][0]) - float(b["notes"][i][0])), 0.1, "the drift stays small: it is still the tune")


func test_night_is_slower_and_stays_out_of_the_low_register() -> void:
	var day: Dictionary = HealScore.phrase(3, 0, 0, false, _rng, _cfg)
	var night: Dictionary = HealScore.phrase(3, 0, 0, true, _rng, _cfg)
	assert_gt(float(night["len"]), float(day["len"]))
	assert_eq(_midi(night), _midi(day), "not an octave down: low thirds beat against the pad like a rotor")


func test_it_never_plays_over_anything_else() -> void:
	assert_true(HealScore.may_start(_with({}), _cfg), "the plain case: quiet play after the first CD")
	var blockers: Dictionary = {
		"a song": {"song": "sunbaked"}, "a story moment's song": {"moment": "launch"}, "a scratched CD": {"scratch": "x"},
		"the radio's Stop": {"radio": "off"}, "before the first CD (the landing stays quiet)": {"first_cd": false},
		"the title screen": {"context": "menu"}, "the opening film's songs": {"context": "intro"}, "a film": {"film": true},
		"the pause menu": {"paused": true}, "the jukebox hush or a muted Music slider": {"hushed": true},
		"a cinematic mood": {"mood": "cinematic"}, "the ending": {"mood": "homecoming"}, "loading": {"loading": true},
		"enabled: false": {"enabled": false},
	}
	for why: String in blockers:
		assert_false(HealScore.may_sound(_with(blockers[why])), why)
		assert_false(HealScore.may_start(_with(blockers[why]), _cfg), why)
	assert_false(HealScore.may_start(_with({"duck": 0.6}), _cfg), "WREN is speaking: wait")
	assert_true(HealScore.may_sound(_with({"duck": 0.6})), "but a phrase already playing is only ducked, not cut")
	assert_false(HealScore.may_start(_with({"since_song": 10.0}), _cfg), "a song has just ended: leave its silence")
	assert_false(HealScore.may_start(_with({"song_in": 15.0}), _cfg), "a song is due: do not start under it")


func test_one_phrase_then_a_long_quiet() -> void:
	var h: HealScore = _node()
	var s: Dictionary = _with({})
	var on: float = 0.0
	var total: float = 3600.0
	var t: float = 0.0
	while t < total:
		h.tick(0.25, s.duplicate())
		if h.playing():
			on += 0.25
		t += 0.25
	assert_between(h.phrases_played, 15, 45, "about one phrase every minute and a half to three on green ground")
	assert_lt(on / total, 0.3, "silent most of the time: %d phrases, sounding %.0f%% of an hour" % [h.phrases_played, 100.0 * on / total])
	var waste: HealScore = _node()
	var w: Dictionary = _with({"dirty": 0.95, "green": 0.0})
	t = 0.0
	while t < total:
		waste.tick(0.25, w.duplicate())
		t += 0.25
	assert_lt(waste.phrases_played, h.phrases_played, "rarer still over junk: %d an hour" % waste.phrases_played)
	assert_gt(waste.phrases_played, 8)


func test_a_song_cuts_the_phrase_short_and_gets_its_silence_after() -> void:
	var h: HealScore = _node()
	var s: Dictionary = _with({})
	var t: float = 0.0
	while not h.playing() and t < 400.0:
		h.tick(0.25, s.duplicate())
		t += 0.25
	assert_true(h.playing(), "a phrase began")
	var song: Dictionary = _with({"song": "sunbaked"})
	for i: int in 12:
		h.tick(0.25, song.duplicate())
	assert_false(h.playing(), "gone within three seconds of the song starting")
	var before: int = h.phrases_played
	for i: int in 2400:  # the song plays for ten minutes
		h.tick(0.25, song.duplicate())
	assert_eq(h.phrases_played, before, "nothing under the song")
	for i: int in int(float(_cfg["after_song_s"]) / 0.25) - 4:
		h.tick(0.25, s.duplicate())
	assert_eq(h.phrases_played, before, "and nothing in the first quiet after it")


func test_it_is_quieter_than_the_old_score_and_never_near_clipping() -> void:
	var pcm: Dictionary = HealScore.build_pcm()
	for st: int in 4:
		var ph: Dictionary = HealScore.phrase(st, st, 0, false, _rng, _cfg)
		var mix: PackedFloat32Array = HealScore.render(ph, pcm, _cfg)
		var peak: float = 0.0
		var sq: float = 0.0
		var n: int = int(float(ph["len"]) * 22050.0)
		for i: int in n:
			peak = maxf(peak, absf(mix[i]))
			sq += mix[i] * mix[i]
		var rms: float = linear_to_db(sqrt(sq / n))
		# The generative score sat at about -26 dBFS RMS before the bus (docs/AUDIO.md, "Mix").
		assert_between(rms, -44.0, -33.0, "%s: RMS %.1f dBFS" % [HealScore.STAGES[st], rms])
		assert_lt(linear_to_db(peak), -16.0, "%s: peak %.1f dBFS" % [HealScore.STAGES[st], linear_to_db(peak)])
		assert_almost_eq(mix[0], 0.0, 0.0005, "starts from silence")
		assert_almost_eq(mix[n - 1], 0.0, 0.002, "the pad ends in silence")


func test_the_swell_has_no_step() -> void:
	var prev: float = 0.0
	var t: float = 0.0
	while t < 22.0:
		var v: float = HealScore.swell(t, 6.0)
		assert_lt(absf(v - prev), 0.02, "a smooth rise and fall")
		prev = v
		t += 0.05
	assert_eq(HealScore.swell(0.0, 6.0), 0.0)
	assert_eq(HealScore.swell(HealScore.ATTACK_S + 3.0, 6.0), 1.0)


func test_the_data_file_keeps_the_quiet() -> void:
	for st: int in 4:
		assert_gte(HealScore.gap_of(st, _cfg).x, 60.0, "%s: at least a minute between phrases" % HealScore.STAGES[st])
	assert_gte(float(_cfg["after_song_s"]), 30.0)
	assert_lte(float(_cfg["level_db"]), -14.0)
