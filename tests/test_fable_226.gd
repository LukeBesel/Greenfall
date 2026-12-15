extends GutTest
## [F226] Three owned songs and one scratched disc on the real deck, with scene changes between
## songs. How often does a song come back too early, and what causes the cases that should
## never happen (the same song twice in a row)?

const Bench := preload("res://tools/fable/f226/rotation_bench.gd")
const Pick := preload("res://systems/fable/f226/rotation_pick.gd")

var _b: Bench


func before_each() -> void:
	for id: String in Bench.OWNED + [Bench.BROKEN]:
		if not Tunes.has_file(id):
			pending("song file %s is missing on this checkout" % id)
			return
	_b = Bench.new()
	_b.begin(self)


func after_each() -> void:
	if _b:
		_b.end()
		_b = null


func _real(radio: String, p: float, kinds: Array[String], sessions: int, songs: int) -> Dictionary:
	var all := {}
	for s: int in sessions:
		_b.reset(s + 1, radio)
		assert_eq(Bench.owned_now(), Bench.OWNED, "a new game owns exactly these three after the first CD")
		var rng := RandomNumberGenerator.new()
		rng.seed = 226000 + s
		_b.session(songs, p, kinds, rng)
		Bench.add(all, Bench.tally(_b.heard))
	return all


func _model(picker: Callable, remember: bool, p: float, kinds: Array[String], sessions: int, songs: int, seed0: int) -> Dictionary:
	var all := {}
	for s: int in sessions:
		Bench.add(all, Bench.tally(Bench.model(picker, songs, p, kinds, seed0 + s, remember)))
	return all


func _shipped(pool: Array[String], recent: Array, rng: RandomNumberGenerator, w: Callable, _remembered: String) -> String:
	return Tunes._weighted(pool, recent, rng, w)


func _line(label: String, t: Dictionary) -> void:
	gut.p("[F226] %-34s songs %4d | early %5.1f%% | immediate %4.1f%% %s | longest wait %d" % [label, t.songs,
		100.0 * t.early / maxf(1.0, t.songs), 100.0 * t.immediate / maxf(1.0, t.songs), JSON.stringify(t.immediate_after), t.longest_wait])


func test_the_real_deck_with_no_scene_change_never_repeats_at_once() -> void:
	if _b == null:
		return
	var cd := _real("shuffle", 0.0, [], 4, 150)
	_line("real CD player, no changes", cd)
	assert_eq(cd.immediate, 0)
	assert_between(float(cd.early) / cd.songs, 0.40, 0.60, "a free choice between the other two: about half")
	var bg := _real("", 0.0, [], 4, 150)
	_line("real background, no changes", bg)
	assert_eq(bg.immediate, 0)
	gut.p("[F226] background shares: %s (the main theme is picked 6 times in 10 whenever it may play)" % JSON.stringify(bg.share))


func test_which_scene_changes_let_a_song_play_twice_in_a_row() -> void:
	if _b == null:
		return
	var guilty: Dictionary = {}
	for kind: String in Bench.KINDS:
		var t := _real("shuffle", 0.5, [kind], 4, 150)
		_line("real CD player, %s half the time" % kind, t)
		guilty[kind] = t.immediate
	assert_eq(guilty["title"], 0, "the title and back keeps what was heard")
	assert_eq(guilty["load"], 0, "a loading screen keeps what was heard")
	for kind: String in ["restart", "broken"]:
		if guilty[kind] > 0:
			gut.p("[F226] reproduced on the shipped deck: '%s' lets the same song play twice in a row (%d times)" % [kind, guilty[kind]])
		else:
			gut.p("[F226] the shipped deck no longer repeats at once after '%s'" % kind)


func test_the_pick_model_agrees_with_the_real_deck() -> void:
	if _b == null:
		return
	var kinds: Array[String] = ["restart", "broken"]
	var real := _real("shuffle", 0.5, kinds, 6, 150)
	var model := _model(_shipped, false, 0.5, kinds, 6, 150, 900)
	_line("real CD player, restart+broken", real)
	_line("model of the shipped rule", model)
	assert_almost_eq(float(real.immediate) / real.songs, float(model.immediate) / model.songs, 0.05)
	assert_almost_eq(float(real.early) / real.songs, float(model.early) / model.songs, 0.08)


func test_the_candidate_rule_removes_every_repeat_at_once_and_keeps_the_choice_free() -> void:
	var kinds: Array[String] = ["restart", "broken"]
	var a := _model(_shipped, false, 0.5, kinds, 20, 300, 100)
	var b := _model(Pick.pick, true, 0.5, kinds, 20, 300, 100)
	_line("shipped rule, 6000 songs", a)
	_line("candidate rule, 6000 songs", b)
	assert_gt(a.immediate, 0)
	assert_eq(b.immediate, 0)
	# Still a free choice between the other two: each song gets about a third of the plays.
	for id: String in Bench.OWNED:
		assert_between(float(b.share[id]) / b.songs, 0.30, 0.37, id)
	assert_between(float(b.early) / b.songs, 0.42, 0.58)
	# Without the remembered song the candidate still fixes the scratched disc's half.
	var c := _model(Pick.pick, false, 0.5, kinds, 20, 300, 100)
	_line("candidate, nothing remembered", c)
	assert_false(c.immediate_after.keys().any(func(k: String) -> bool: return not k.contains("restart")), "only a restart is left")


func test_the_candidate_is_the_shipped_rule_when_recent_holds_only_pool_songs() -> void:
	var pool: Array[String] = ["a", "b", "c", "d", "e", "f", "g"]
	var even := func(_id: String) -> float: return 1.0
	for s: int in 200:
		var r1 := RandomNumberGenerator.new()
		var r2 := RandomNumberGenerator.new()
		r1.seed = s
		r2.seed = s
		var recent: Array = []
		var mix := RandomNumberGenerator.new()
		mix.seed = 5000 + s
		var last := ""
		for i: int in mix.randi() % 7:
			var id: String = pool[mix.randi() % pool.size()]
			if id != last and not (id in recent):  # the deck never appends the same id twice running
				recent.append(id)
				last = id
		assert_eq(Pick.pick(pool, recent, r1, even), Tunes._weighted(pool, recent, r2, even), str(recent))
