extends GutTest
## O093: the random music selector over partial libraries and missing audio files.
## Real game calls only: Tunes.pick_any / pick_next / pick_main_rule / adjacent / play /
## setup_title / moment_songs, and the real deck (audio/tunes_director.gd) stepped by hand.
## Real audio files (no file_override): a "missing" or "broken" song is simulated by pointing
## Tunes._files at a path that does not exist, or at a junk file written to user://.
## Metrics are printed as "[o093] ..." lines.

const Director := preload("res://audio/tunes_director.gd")
const SEED := 930093
## Songs that have real audio files in this build and are not secret.
const REAL: Array[String] = ["greenfall_main", "sunbaked", "morning_shift", "clean_sweep", "sprout_step",
	"neon_gutters", "old_town_at_rest", "strip_mine_shuffle", "dune_caravan", "glass_dunes",
	"low_tide_lofi", "salt_and_sails", "aurora_drift", "ember_market", "verdance_in_bloom", "fall_of_lm1"]

var _flags: Dictionary
var _stats: Dictionary
var _override: Dictionary
var _mood: String


func before_each() -> void:
	Audio._duck_until_us = 0
	Audio._duck = 0.0
	_flags = GameState.flags
	_stats = GameState.stats
	_override = Tunes.file_override
	_mood = Audio.get_music_mood()
	GameState.flags = {"songs": {"found": [], "first_cd": true}}
	GameState.stats = {}
	Tunes.file_override = {}
	Tunes.reload()


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	Tunes.file_override = _override
	Tunes.reload()
	if _mood != "":
		Audio.set_music_mood(_mood)


# --- helpers -------------------------------------------------------------------------------

func _own(ids: Array) -> void:
	var f: Array = []
	for id: Variant in ids:
		if not Tunes.is_start(str(id)):
			f.append(str(id))
	GameState.flags = {"songs": {"found": f, "first_cd": true}}


func _deck(seed_: int) -> Node:
	var d: Node = Director.new()
	d.manual = true
	add_child_autofree(d)
	d.rng.seed = seed_
	d.set_context("play")
	return d


## Steps the deck: the playing song is pushed to its end, one tick picks the next.
## Returns every song_started id (the audible sequence).
func _radio_run(d: Node, n: int) -> Array[String]:
	var starts: Array[String] = []
	var cb := func(id: String) -> void: starts.append(id)
	d.song_started.connect(cb)
	d.set_radio(Tunes.SHUFFLE)
	var guard: int = 0
	while starts.size() < n and guard < n * 4:
		guard += 1
		var s: Dictionary = d._slot[d._main]
		if str(s["id"]) != "":
			s["t"] = float(s["len"])
		d.tick(0.1)
	d.song_started.disconnect(cb)
	return starts


static func _repeats(seq: Array) -> int:
	var r: int = 0
	for i: int in range(1, seq.size()):
		if seq[i] == seq[i - 1]:
			r += 1
	return r


static func _counts(seq: Array) -> Dictionary:
	var c: Dictionary = {}
	for id: Variant in seq:
		c[id] = int(c.get(id, 0)) + 1
	return c


## Pearson chi-square against a uniform split over `cats`.
static func _chi2(seq: Array, cats: Array) -> float:
	var c: Dictionary = _counts(seq)
	var e: float = float(seq.size()) / float(cats.size())
	var x: float = 0.0
	for k: Variant in cats:
		var o: float = float(c.get(k, 0))
		x += (o - e) * (o - e) / e
	return x


## Chi-square critical value at p = 0.001 (Wilson-Hilferty, z = 3.0902).
static func _crit(df: int) -> float:
	var k: float = float(df)
	var a: float = 2.0 / (9.0 * k)
	return k * pow(1.0 - a + 3.0902 * sqrt(a), 3.0)


func _leaks(seq: Array, owned: Array) -> int:
	var n: int = 0
	for id: Variant in seq:
		if str(id) != "" and not owned.has(str(id)):
			n += 1
	return n


# --- 1. The library as the game sees it ----------------------------------------------------

func test_real_library_and_start_songs() -> void:
	var avail: Array[String] = Tunes.available()
	print("[o093] available (real files): %d %s" % [avail.size(), ",".join(avail)])
	for id: String in REAL:
		assert_has(avail, id, "real file present: " + id)
	_own([])
	assert_eq(Tunes.found(), ["greenfall_main"] as Array[String], "a library with no CD owns the main theme only")


# --- 2. Partial libraries: the CD player's shuffle (pick_any) over the real deck ------------

func test_radio_shuffle_partial_libraries() -> void:
	var sizes: Array[int] = [1, 2, 3, 5, 8, 16]
	for n_owned: int in sizes:
		var owned: Array[String] = []
		for i: int in n_owned:
			owned.append(REAL[i])
		_own(owned)
		assert_eq(Tunes.found().size(), n_owned, "owned set size %d" % n_owned)
		var d := _deck(SEED + n_owned)
		var draws: int = 400 * n_owned
		var seq := _radio_run(d, draws)
		var leaks := _leaks(seq, owned)
		var reps := _repeats(seq)
		var chi := _chi2(seq, owned)
		print("[o093] radio shuffle N=%d draws=%d leaks=%d immediate_repeats=%d chi2=%.2f crit(p=.001,df=%d)=%.2f counts=%s" % [
			n_owned, seq.size(), leaks, reps, chi, n_owned - 1, _crit(maxi(1, n_owned - 1)), str(_counts(seq))])
		assert_eq(seq.size(), draws, "the deck keeps picking (N=%d)" % n_owned)
		assert_eq(leaks, 0, "no locked song (N=%d)" % n_owned)
		if n_owned >= 2:
			assert_eq(reps, 0, "no song twice in a row while another is owned (N=%d)" % n_owned)
			assert_lt(chi, _crit(n_owned - 1), "uniform within p=.001 (N=%d)" % n_owned)
		d.set_context("none")


func test_pick_any_zero_library_returns_nothing() -> void:
	_own([])
	Tunes.clear_cache()
	Tunes.cfg()
	Tunes._files["greenfall_main"] = "res://tools/opus/o093/no_main_theme.ogg"  # the main theme's file is gone
	assert_null(Tunes.stream("greenfall_main"), "the real loader refuses it and marks it broken")
	assert_eq(Tunes.found(), [] as Array[String])
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for i: int in 200:
		assert_eq(Tunes.pick_any([], rng), "", "empty library: nothing, never a locked song")
	var d := _deck(SEED)
	var seq := _radio_run(d, 5)
	assert_eq(seq, [] as Array[String], "the deck stays quiet with an empty library")
	assert_false(d.hush, "nothing hushes the synth score")
	d.set_context("none")


# --- 3. Missing and unloadable files -------------------------------------------------------

func test_owned_song_with_missing_file_is_skipped_not_looped() -> void:
	var owned: Array[String] = ["greenfall_main", "sunbaked", "morning_shift", "clean_sweep"]
	_own(owned)
	Tunes.clear_cache()
	Tunes._files["morning_shift"] = "res://tools/opus/o093/no_such_song.ogg"  # listed, never loads
	var junk := "user://o093_junk.ogg"
	var f := FileAccess.open(junk, FileAccess.WRITE)
	var b := PackedByteArray()
	b.resize(4096)
	for i: int in b.size():
		b[i] = (i * 37) % 251
	f.store_buffer(b)
	f.close()
	Tunes._files["clean_sweep"] = junk  # present on disk but not audio
	assert_true(Tunes.has_file("morning_shift"), "before a load attempt the song looks playable")
	var d := _deck(SEED + 31)
	var seq := _radio_run(d, 600)
	print("[o093] missing/junk files: draws=%d counts=%s repeats=%d broken=%s" % [seq.size(), str(_counts(seq)), _repeats(seq), str(Tunes._broken.keys())])
	var errs: Array = get_errors()
	print("[o093] engine errors from the junk file: %d" % errs.size())
	for e: Variant in errs:
		e.handled = true
	assert_eq(seq.size(), 600, "the deck does not stall")
	assert_does_not_have(seq, "morning_shift", "a missing file never starts")
	assert_does_not_have(seq, "clean_sweep", "a junk file never starts")
	assert_eq(_leaks(seq, owned), 0, "no locked song as a fallback")
	assert_eq(_repeats(seq), 0, "two loadable songs alternate, never repeat")
	assert_false(Tunes.has_file("morning_shift"), "marked broken after one try")
	assert_eq(Tunes.found(), ["greenfall_main", "sunbaked"] as Array[String])
	d.set_context("none")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(junk))


func test_every_owned_song_broken_falls_silent_not_locked() -> void:
	var owned: Array[String] = ["greenfall_main", "sunbaked"]
	_own(owned)
	Tunes.clear_cache()
	for id: String in owned:
		Tunes._files[id] = "res://tools/opus/o093/gone_%s.ogg" % id
	var d := _deck(SEED + 32)
	var starts: Array[String] = []
	d.song_started.connect(func(id: String) -> void: starts.append(id))
	d.set_radio(Tunes.SHUFFLE)
	for i: int in 2000:
		d.tick(0.1)
	print("[o093] all-owned-broken: starts=%s broken=%s current='%s' hush=%s" % [str(starts), str(Tunes._broken.keys()), d.current(), str(d.hush)])
	assert_eq(starts, [] as Array[String], "nothing starts; no locked song fills in (clean_sweep etc. have real files)")
	assert_eq(d.current(), "")
	assert_false(d.hush, "the synth score plays instead")
	d.set_context("none")


func test_background_skips_broken_song_then_recovers() -> void:
	var owned: Array[String] = ["greenfall_main", "sunbaked", "morning_shift"]
	_own(owned)
	Tunes.clear_cache()
	Tunes._files["sunbaked"] = "res://tools/opus/o093/no_such_song.ogg"
	Audio.set_music_mood("explore")
	var d := _deck(SEED + 33)
	var starts: Array[String] = []
	d.song_started.connect(func(id: String) -> void: starts.append(id))
	var planet: String = d._planet()
	for i: int in 400:
		d.gap_left = 0.0
		var s: Dictionary = d._slot[d._main]
		if str(s["id"]) != "":
			s["t"] = float(s["len"])
		d.tick(0.1)
	print("[o093] background with broken sunbaked on %s: starts=%d counts=%s" % [planet, starts.size(), str(_counts(starts))])
	assert_gt(starts.size(), 50, "background keeps choosing songs")
	assert_does_not_have(starts, "sunbaked")
	assert_eq(_leaks(starts, owned), 0)
	d.set_context("none")


# --- 4. Locked-song leakage through every picking path --------------------------------------

func test_no_leak_pick_next_all_planets_moods() -> void:
	var owned: Array[String] = ["greenfall_main", "sunbaked", "morning_shift", "verdance_in_bloom", "glass_dunes"]
	_own(owned)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 4
	var total: int = 0
	var leaks: int = 0
	for planet: String in Tunes.planet_ids():
		for mood: String in ["explore", "night", "base"]:
			for rest: float in [0.0, 1.0]:
				var recent: Array[String] = []
				for i: int in 300:
					var id: String = Tunes.pick_next(planet, mood, rest, recent, rng)
					if id == "":
						continue
					total += 1
					if not owned.has(id):
						leaks += 1
					recent.append(id)
					if recent.size() > 6:
						recent.remove_at(0)
	print("[o093] pick_next leakage: picks=%d leaks=%d" % [total, leaks])
	assert_gt(total, 1000)
	assert_eq(leaks, 0)


func test_no_leak_menu_skip_play_restore() -> void:
	var owned: Array[String] = ["greenfall_main", "sunbaked", "morning_shift"]
	_own(owned)
	# Skip (Tunes.adjacent) walks the owned list only.
	for id: String in owned:
		for step: int in [-1, 1]:
			var a := Tunes.adjacent(id, step)
			assert_true(a == "" or owned.has(a), "skip %s %d -> %s" % [id, step, a])
	assert_eq(Tunes.adjacent("clean_sweep", 1), "", "a locked song is no anchor for skip")
	# Picking a locked song by id is refused at every gate.
	for id: String in ["clean_sweep", "dune_caravan", "harbor_lights", "fall_of_lm1"]:
		assert_false(Tunes.can_play(id), "can_play locked " + id)
		assert_false(Tunes.play(id), "Tunes.play locked " + id)
		assert_false(Radio.play(id), "Radio.play locked " + id)
	# The title: the pool is the shown save's own songs.
	var d: Node = Tunes.director()
	assert_not_null(d)
	var old_pool: Array[String] = d.menu_pool.duplicate()
	var old_ctx: String = d.context
	Tunes.setup_title({"flags": {"songs": {"found": ["sunbaked"]}}})
	var pool: Array[String] = d.menu_pool.duplicate()
	print("[o093] title pool for a save owning sunbaked: %s" % str(pool))
	assert_eq(pool, ["greenfall_main", "sunbaked"] as Array[String])
	Tunes.setup_title({})
	assert_eq(d.menu_pool, ["greenfall_main"] as Array[String], "a new save: the main theme only")
	d.set_menu_pool(old_pool)
	d.set_context(old_ctx)


func test_restore_after_profile_switch_drops_unowned_selection() -> void:
	# Profile A owned clean_sweep and left the deck on it; profile B does not own it.
	_own(["greenfall_main", "sunbaked"])
	Radio.st()["song"] = "clean_sweep"
	var deck := Radio.new()
	add_child_autofree(deck)
	var d: Node = Tunes.director()
	var old_radio: String = d.radio
	deck._restore_selection()
	var mode := Tunes.radio_mode()
	print("[o093] restore with saved unowned clean_sweep -> radio mode '%s'" % mode)
	assert_ne(mode, "clean_sweep", "an unowned saved selection is not restored")
	d.set_radio(old_radio, true)


func test_deck_itself_does_not_recheck_ownership() -> void:
	# Defence-in-depth probe: the deck trusts whoever set `radio`. Not a live leak while every
	# caller validates (Tunes.play / Radio._restore_selection), but recorded as a blind spot.
	_own(["greenfall_main", "sunbaked", "clean_sweep"])
	var d := _deck(SEED + 5)
	d.set_radio("clean_sweep")
	d.tick(0.1)
	assert_eq(d.current(), "clean_sweep")
	_own(["greenfall_main", "sunbaked"])  # the collection changes under the deck (profile swap)
	var s: Dictionary = d._slot[d._main]
	s["t"] = float(s["len"])
	d.tick(0.1)
	d.tick(0.1)
	print("[o093] stale radio id after ownership change -> current '%s'" % d.current())
	assert_eq(d.current(), "clean_sweep", "documented: the deck repeats a stale id until someone resets radio")
	d.set_context("none")


func test_moment_songs_play_unowned_by_design() -> void:
	_own(["greenfall_main"])
	var out: Dictionary = {}
	for m: String in ["intro", "launch", "ending", "base_restored"]:  # the moments the game plays (callers of play_moment / intro_start)
		for planet: String in Tunes.planet_ids():
			for id: String in Tunes.moment_songs(m, planet):
				if not Tunes.found().has(id):
					out[m + ":" + id] = true
	print("[o093] unowned songs reachable through story moments (by design, not random): %s" % str(out.keys()))
	assert_eq(out.keys(), ["intro:fall_of_lm1"], "only the intro's cinematic score, which needs no CD")


# --- 5. Immediate repeats in the background shuffle (pick_main_rule) ------------------------

func test_background_repeats_when_one_other_song_fits() -> void:
	# The documented rule (systems/tunes.gd pick_next): "Never the last one twice in a row while
	# another fits". pool = {main theme, X}, last heard X.
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 6
	var pool: Array[String] = ["greenfall_main", "sunbaked"]
	var n: int = 20000
	var rep: int = 0
	for i: int in n:
		var id := Tunes.pick_main_rule(pool, ["greenfall_main", "sunbaked"], rng, func(_x: String) -> float: return 1.0, 0.6)
		if id == "sunbaked":
			rep += 1
	print("[o093] pick_main_rule pool={main,X} last=X: X again %d/%d = %.4f" % [rep, n, float(rep) / n])
	assert_almost_eq(float(rep) / n, 0.4, 0.02, "counterexample: X repeats with p = 1 - main_share")


func test_background_repeat_reachable_in_game_pool() -> void:
	# A partial library the game really reaches: the first CD with its bonus track's file missing
	# (owned = main theme + Sunbaked), or any {main theme, one CD}. Real pick_next on every planet/mood.
	var cells: Array[String] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 7
	var worst: float = 0.0
	for x: String in REAL:
		if x == "greenfall_main":
			continue
		_own(["greenfall_main", x])
		for planet: String in Tunes.planet_ids():
			for mood: String in ["explore", "night"]:
				for rest: float in [0.0, 1.0]:
					var pool: Array[String] = []
					for id: String in Tunes.shuffle_pool():
						if Tunes.fits(id, planet, mood, rest):
							pool.append(id)
					if pool.size() != 2:
						continue
					var reps: int = 0
					for i: int in 2000:
						if Tunes.pick_next(planet, mood, rest, ["greenfall_main", x], rng) == x:
							reps += 1
					worst = maxf(worst, reps / 2000.0)
					if planet == "verdance" and rest == 0.0:
						cells.append("%s/%s {%s} X-again=%.3f" % [planet, mood, ",".join(pool), reps / 2000.0])
	print("[o093] verdance cells with pool {main, X}, last heard X: %s" % str(cells))
	assert_true(cells.size() > 0, "such cells exist for a partial library")
	assert_gt(worst, 0.3, "and X comes back immediately ~40% of the time")


func test_radio_shuffle_repeat_after_reselect() -> void:
	# Two owned songs. Shuffle plays A; the player picks B; then Shuffle again while A still fades:
	# the deck brings A back without noting it in `recent`, so at A's end the shuffle picks A again.
	_own(["greenfall_main", "sunbaked"])
	var d := _deck(SEED + 8)
	var starts: Array[String] = []
	d.song_started.connect(func(id: String) -> void: starts.append(id))
	d.set_radio(Tunes.SHUFFLE)
	d.tick(0.1)
	var a: String = d.current()
	var b: String = "sunbaked" if a == "greenfall_main" else "greenfall_main"
	d.tick(5.0)
	d.set_radio(b)
	d.tick(0.1)
	d.set_radio(Tunes.SHUFFLE)
	d.tick(0.1)
	var resumed: String = d.current()
	var s: Dictionary = d._slot[d._main]
	s["t"] = float(s["len"]) - 0.05
	for i: int in 3:
		d.tick(0.1)
	var after: String = d.current()
	print("[o093] reselect probe: A=%s B=%s shuffle resumed=%s then=%s starts=%s recent=%s" % [a, b, resumed, after, str(starts), str(d.recent)])
	assert_eq(resumed, a, "shuffle resumes the fading A (B is excluded)")
	assert_eq(after, a, "counterexample: A plays again straight after A with B owned")
	d.set_context("none")


func test_coupon_collector_and_longest_wait() -> void:
	# All 16 non-secret real songs owned: how long until every one is heard (pick_any, 300 runs).
	var owned: Array[String] = REAL.duplicate()
	_own(owned)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 9
	var total: int = 0
	var worst: int = 0
	var worst_gap: int = 0
	for run: int in 300:
		var seen: Dictionary = {}
		var recent: Array[String] = []
		var last_at: Dictionary = {}
		var k: int = 0
		while seen.size() < owned.size():
			var id := Tunes.pick_any(recent, rng)
			if last_at.has(id):
				worst_gap = maxi(worst_gap, k - int(last_at[id]))
			last_at[id] = k
			seen[id] = true
			recent.append(id)
			if recent.size() > 6:
				recent.remove_at(0)
			k += 1
		total += k
		worst = maxi(worst, k)
	print("[o093] N=16 full rotation: mean %.1f picks, worst %d, longest gap between hearings %d" % [total / 300.0, worst, worst_gap])
	assert_gt(total / 300.0, 16.0)
