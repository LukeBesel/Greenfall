extends GutTest
## O195: shuffled playback over a library that changes mid-session. Drives the real pick rules
## (Tunes.pick_any for the CD player's Shuffle, Tunes.pick_next for the background songs) with the
## deck's own memory of recent songs, and the real TunesDirector (manual ticks, real song files),
## while CDs are granted mid-round, scratched discs are held and played, the planet changes and the
## profile is swapped through a JSON round trip. Measures starvation (count share, chi-square vs
## uniform, longest wait in picks) and checks that no locked song is ever picked or started.
## Fixed seeds; numbers are printed with the "[o195]" tag for docs/opus/O195.md.

const Director := preload("res://audio/tunes_director.gd")
const SEEDS: Array[int] = [11, 23, 37, 41, 59]
const PLANETS: Array[String] = ["verdance", "ochre", "tidewell", "rime", "anvil"]

var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	Audio._duck_until_us = 0
	Audio._duck = 0.0
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	GameState.stats = {}
	Tunes.file_override = {}
	Tunes.reload()


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	Tunes.file_override = {}
	Tunes.reload()


# --- Helpers -----------------------------------------------------------------------------

func _all_files() -> void:
	for s: Dictionary in Tunes.songs():
		Tunes.file_override[str(s["id"])] = true


func _profile(found: Array) -> Dictionary:
	return {"songs": {"found": found.duplicate(), "first_cd": true}}


## A save written and read back (what a profile load hands GameState).
func _reload(flags: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(flags))


## The deck's memory (audio/tunes_director.gd _start): append unless it repeats the last, keep 6.
static func _remember(recent: Array, id: String) -> void:
	if recent.is_empty() or recent[recent.size() - 1] != id:
		recent.append(id)
	while recent.size() > 6:
		recent.remove_at(0)


## Unlocked right now: owned (start or found), file present, not a held preview, earned if secret.
func _legal(id: String) -> bool:
	return id in Tunes.found() and Tunes.has_file(id) and not (id in Tunes.held()) \
		and (not Tunes.is_secret(id) or Tunes.is_found(id))


## Ids a CD can unlock (not start songs, not secrets), data order.
func _cd_ids() -> Array[String]:
	var out: Array[String] = []
	for s: Dictionary in Tunes.songs():
		var id := str(s["id"])
		if not Tunes.is_start(id) and not Tunes.is_secret(id) and Tunes.has_file(id):
			out.append(id)
	return out


static func _chi2(counts: Dictionary, ids: Array, total: int) -> float:
	var e: float = float(total) / float(ids.size())
	var x: float = 0.0
	for id: String in ids:
		var o: float = float(counts.get(id, 0))
		x += (o - e) * (o - e) / e
	return x


## Chi-square critical value at p = 0.001 (Wilson-Hilferty).
static func _chi2_crit(df: int) -> float:
	var a: float = 2.0 / (9.0 * df)
	return df * pow(1.0 - a + 3.09 * sqrt(a), 3.0)


# --- 1. CD player Shuffle, fixed libraries: evenness and longest wait -------------------------

func test_shuffle_fixed_libraries_even_and_no_starvation() -> void:
	_all_files()
	var cds := _cd_ids()
	for n: int in [2, 3, 6, 12, 18, 40, 91]:  # 91: every CD in data/songs.json
		var found: Array = cds.slice(0, n - 1)  # plus the main theme (a start song)
		GameState.flags = _profile(found)
		var pool: Array[String] = Tunes.found()
		var sizes_ok: bool = pool.size() == mini(n, cds.size() + 1)
		assert_true(sizes_ok, "library of %d has %d songs" % [n, pool.size()])
		var worst_gap: int = 0
		var worst_chi: float = 0.0
		var b2b: int = 0
		var leaks: int = 0
		for sd: int in SEEDS:
			var rng := RandomNumberGenerator.new()
			rng.seed = sd * 1000 + n
			var recent: Array = []
			var counts: Dictionary = {}
			var last_at: Dictionary = {}
			var picks: int = 400 * pool.size()
			var prev: String = ""
			for k: int in picks:
				var id: String = Tunes.pick_any(recent, rng)
				if not (id in pool):
					leaks += 1
				if id == prev and pool.size() > 1:
					b2b += 1
				prev = id
				counts[id] = int(counts.get(id, 0)) + 1
				worst_gap = maxi(worst_gap, k - int(last_at.get(id, -1)))
				last_at[id] = k
				_remember(recent, id)
			for id: String in pool:  # the wait at the end of the run counts too
				worst_gap = maxi(worst_gap, picks - int(last_at.get(id, -1)))
			worst_chi = maxf(worst_chi, _chi2(counts, pool, picks))
		var crit: float = _chi2_crit(pool.size() - 1) if pool.size() > 1 else 0.0
		print("[o195] shuffle N=%d picks/seed=%d worst_gap=%d (%.1fN) worst_chi2=%.1f crit(p=.001,df=%d)=%.1f b2b=%d leaks=%d" % [
			pool.size(), 400 * pool.size(), worst_gap, float(worst_gap) / pool.size(), worst_chi, pool.size() - 1, crit, b2b, leaks])
		assert_eq(leaks, 0, "N=%d: nothing outside the library" % pool.size())
		assert_eq(b2b, 0, "N=%d: never the same song twice in a row" % pool.size())
		if pool.size() > 1:
			assert_lt(worst_chi, crit, "N=%d: counts consistent with uniform" % pool.size())
		# Fresh draws (a window of at most 6) wait like a geometric variable: the longest wait over
		# M picks grows as N * ln(M). Bound it there; Fable F133's bag would bound it by 2N.
		assert_lt(float(worst_gap), pool.size() * (log(float(400 * pool.size() * SEEDS.size())) + 4.0),
			"N=%d: longest wait stays within the memoryless bound" % pool.size())


# --- 2. CD player Shuffle over a changing library ------------------------------------------

func test_shuffle_over_changing_library_never_leaks_and_hears_new_cds() -> void:
	_all_files()
	var cds := _cd_ids()
	var secrets: Array[String] = []
	for s: Dictionary in Tunes.songs():
		if Tunes.is_secret(str(s["id"])):
			secrets.append(str(s["id"]))
	var total_picks: int = 0
	var leaks: Array = []
	var worst_latency: int = 0  # picks from a grant until the new CD is first heard
	var worst_rel_gap: float = 0.0
	var empty_with_songs: int = 0
	var swaps: int = 0
	var grants_n: int = 0
	var held_n: int = 0
	for sd: int in SEEDS:
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var ev := RandomNumberGenerator.new()
		ev.seed = sd * 7919
		var a: Dictionary = _profile(["sunbaked"])
		var b: Dictionary = _profile(cds.slice(10, 16))
		GameState.flags = a
		var on_a: bool = true
		var recent: Array = []
		var waiting: Dictionary = {}  # granted id -> pick index of the grant
		var last_at: Dictionary = {}
		var next_event: int = ev.randi_range(5, 40)
		for k: int in 6000:
			if k == next_event:
				next_event = k + ev.randi_range(5, 60)
				match ev.randi_range(0, 5):
					0, 1:  # a new CD mid-round
						var pick: String = cds[ev.randi_range(0, cds.size() - 1)]
						if Tunes.grant(pick, true):
							waiting[pick] = k
							grants_n += 1
					2:  # a scratched disc kept in the case (a preview, not unlocked)
						if Tunes.hold(cds[ev.randi_range(0, cds.size() - 1)]):
							held_n += 1
					3:  # a secret the player has not earned
						assert_false(Tunes.grant(secrets[ev.randi_range(0, secrets.size() - 1)], true))
					4:  # profile reload: the other save, read back from JSON
						var keep: Dictionary = GameState.flags
						if on_a:
							a = keep
						else:
							b = keep
						on_a = not on_a
						GameState.flags = _reload(a if on_a else b)
						waiting.clear()
						last_at.clear()
						swaps += 1
					5:  # a scratched disc played from the case: one listen, then it breaks
						var case: Array = Tunes.held()
						if not case.is_empty():
							var disc: String = str(case[0])
							assert_true(Tunes.spend_scratched(disc, false))
							_remember(recent, disc)
			var pool: Array[String] = Tunes.found()
			var id: String = Tunes.pick_any(recent, rng)
			total_picks += 1
			if id == "" and not pool.is_empty():
				empty_with_songs += 1
			if id != "" and not _legal(id):
				leaks.append([sd, k, id])
			if waiting.has(id):
				worst_latency = maxi(worst_latency, k - int(waiting[id]))
				waiting.erase(id)
			if last_at.has(id):
				worst_rel_gap = maxf(worst_rel_gap, float(k - int(last_at[id])) / pool.size())
			last_at[id] = k
			_remember(recent, id)
	print("[o195] changing-library shuffle: seeds=%d picks=%d grants=%d held=%d profile_swaps=%d leaks=%d empty_with_songs=%d worst_new_cd_latency=%d worst_gap/N=%.1f" % [
		SEEDS.size(), total_picks, grants_n, held_n, swaps, leaks.size(), empty_with_songs, worst_latency, worst_rel_gap])
	assert_eq(leaks.size(), 0, "no locked, held or unearned song is ever picked: %s" % str(leaks.slice(0, 5)))
	assert_eq(empty_with_songs, 0, "never silent while a song is owned")
	assert_gt(grants_n, 50)
	assert_gt(swaps, 20)
	assert_lt(worst_latency, 200, "a new CD is heard soon after it is found")


# --- 3. Background songs over planet, mood and restoration changes --------------------------

func test_background_shuffle_over_planet_changes_never_leaks() -> void:
	_all_files()
	var cds := _cd_ids()
	var leaks: Array = []
	var unfit: int = 0
	var main_b2b: int = 0
	var totals: Dictionary = {}
	var picks: int = 0
	for sd: int in SEEDS:
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var ev := RandomNumberGenerator.new()
		ev.seed = sd * 104729
		GameState.flags = _profile(["sunbaked", "morning_shift"])
		var recent: Array = []
		var planet: String = "verdance"
		var mood: String = "explore"
		var resto: float = 0.0
		for k: int in 6000:
			if k % 25 == 0:
				match ev.randi_range(0, 3):
					0: planet = PLANETS[ev.randi_range(0, PLANETS.size() - 1)]
					1: mood = "night" if mood == "explore" else "explore"
					2: resto = ev.randf()
					3: Tunes.grant(cds[ev.randi_range(0, cds.size() - 1)], true)
			var id: String = Tunes.pick_next(planet, mood, resto, recent, rng)
			picks += 1
			if id == "":
				continue
			if not _legal(id):
				leaks.append([sd, k, id])
			if not Tunes.fits(id, planet, mood, resto):
				unfit += 1
			if id == Tunes.main_id() and Tunes.last_heard(recent) == id:
				main_b2b += 1
			totals[id] = int(totals.get(id, 0)) + 1
			_remember(recent, id)
	# Owned-but-never-picked over the whole run would be starvation of the background shuffle.
	var never: Array = []
	for id: String in Tunes.found():
		if not totals.has(id):
			never.append(id)
	print("[o195] background shuffle: picks=%d distinct=%d leaks=%d unfit=%d main_b2b=%d main_share=%.3f never_heard_owned(last seed)=%s" % [
		picks, totals.size(), leaks.size(), unfit, main_b2b, float(totals.get(Tunes.main_id(), 0)) / picks, str(never)])
	assert_eq(leaks.size(), 0, "background music never picks a locked song: %s" % str(leaks.slice(0, 5)))
	assert_eq(unfit, 0, "every pick fits the planet and moment")
	assert_eq(main_b2b, 0, "never the main theme twice in a row")


## Weighted shares of the background shuffle on one planet against the rule's own weights.
func test_background_shares_match_weights() -> void:
	_all_files()
	var cds := _cd_ids()
	GameState.flags = _profile(cds.slice(0, 30))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var recent: Array = []
	var counts: Dictionary = {}
	var n: int = 30000
	for k: int in n:
		var id: String = Tunes.pick_next("verdance", "explore", 0.0, recent, rng)
		counts[id] = int(counts.get(id, 0)) + 1
		_remember(recent, id)
	var others: Array[String] = []
	var wsum: float = 0.0
	for id: String in Tunes.found():
		if id != Tunes.main_id() and Tunes.fits(id, "verdance", "explore", 0.0):
			others.append(id)
			wsum += Tunes.weight(id, "verdance")
	var other_picks: int = n - int(counts.get(Tunes.main_id(), 0))
	var worst_ratio: float = 99.0
	var worst_id: String = ""
	for id: String in others:
		var expect: float = other_picks * Tunes.weight(id, "verdance") / wsum
		var ratio: float = float(counts.get(id, 0)) / expect
		if ratio < worst_ratio:
			worst_ratio = ratio
			worst_id = id
		assert_gt(int(counts.get(id, 0)), 0, "%s (weight %.2f) is heard" % [id, Tunes.weight(id, "verdance")])
	print("[o195] background shares on verdance, 30 owned + main, %d picks: main %.3f; lowest observed/weight-expected %.2f (%s, weight %.2f)" % [
		n, float(counts.get(Tunes.main_id(), 0)) / n, worst_ratio, worst_id, Tunes.weight(worst_id, "verdance")])
	assert_gt(worst_ratio, 0.6, "no owned song gets far less than its weight")


# --- 4. Edge libraries: 0, 1, 2 unlocked -----------------------------------------------------

func test_pick_rules_with_zero_one_two_songs() -> void:
	_all_files()
	var rng := RandomNumberGenerator.new()
	rng.seed = 195
	# 0: the main theme's file is missing and nothing is found.
	Tunes.file_override[Tunes.main_id()] = false
	GameState.flags = _profile([])
	assert_eq(Tunes.found().size(), 0)
	for i: int in 50:
		assert_eq(Tunes.pick_any(["sunbaked"], rng), "", "0 songs: nothing, at once")
		assert_eq(Tunes.pick_next("verdance", "explore", 0.0, [], rng), "")
	# 1: only one song.
	GameState.flags = _profile(["sunbaked"])
	var recent: Array = []
	for i: int in 50:
		var id: String = Tunes.pick_any(recent, rng)
		assert_eq(id, "sunbaked", "1 song: it repeats (never an empty pick)")
		_remember(recent, id)
	# 1, and it is the main theme: the main rule returns "" right after it (quiet, never a loop).
	Tunes.file_override[Tunes.main_id()] = true
	GameState.flags = _profile([])
	assert_eq(Tunes.pick_next("verdance", "explore", 0.0, [Tunes.main_id()], rng), "",
		"only the main theme, which just played: a quiet gap, then it may come back")
	assert_eq(Tunes.pick_next("verdance", "explore", 0.0, ["x"], rng), Tunes.main_id())
	# 2: strict alternation.
	GameState.flags = _profile(["sunbaked"])
	recent = []
	var prev: String = ""
	for i: int in 200:
		var id: String = Tunes.pick_any(recent, rng)
		assert_ne(id, prev)
		prev = id
		_remember(recent, id)


# --- 5. The real deck: changing library, scratched discs, profile swaps ----------------------

## Real song files only. The deck is driven to each crossfade point (and sometimes to the very end).
func _deck() -> Node:
	var d: Node = Director.new()
	d.manual = true
	add_child_autofree(d)
	d.rng.seed = 195
	d.set_context("play")
	return d


func test_real_deck_shuffle_over_changing_library() -> void:
	Tunes.file_override = {}  # real files: the songs in audio/songs only
	var with_file: Array[String] = []
	for id: String in _cd_ids():
		with_file.append(id)
	assert_gt(with_file.size(), 8, "enough real files to vary the library")
	var started: Array = []
	var leaks: Array = []
	var d: Node = _deck()
	d.song_started.connect(func(id: String) -> void:
		started.append(id)
		if not _legal(id) and id != str(d.get("scratch")):
			leaks.append([started.size(), id, Tunes.found()]))
	var ev := RandomNumberGenerator.new()
	ev.seed = 1950
	GameState.flags = _profile(["sunbaked"])
	var a: Dictionary = GameState.flags
	var b: Dictionary = _profile(with_file.slice(4, 8))
	var on_a := true
	d.set_radio(Tunes.SHUFFLE)
	var silent_ticks: int = 0
	var run: int = 0
	var longest_silence: int = 0
	var scratches: int = 0
	for step: int in 1500:
		match ev.randi_range(0, 9):
			0:
				Tunes.grant(with_file[ev.randi_range(0, with_file.size() - 1)], true)
			1:
				var keep: Dictionary = GameState.flags
				if on_a:
					a = keep
				else:
					b = keep
				on_a = not on_a
				GameState.flags = _reload(a if on_a else b)
			2:
				var cand: Array[String] = []
				for id: String in with_file:
					if not Tunes.is_found(id):
						cand.append(id)
				if not cand.is_empty() and Tunes.hold(cand[ev.randi_range(0, cand.size() - 1)]):
					if bool(d.call("play_once", str(Tunes.held()[0]))):
						scratches += 1
		# A scratched disc needs its first second on air before it may end (tunes_director _drive).
		if str(d.get("scratch")) != "":
			for i: int in 5:
				d.tick(0.25)
		# Jump to the crossfade point (or the very end), then step.
		var s: Dictionary = d._slot[d._main]
		if str(s["id"]) != "":
			s["t"] = float(s["len"]) - (0.05 if ev.randf() < 0.3 else 3.9)
		for i: int in 8:
			d.tick(0.25)
			if d.current() == "" and not Tunes.found().is_empty():
				silent_ticks += 1
				run += 1
				longest_silence = maxi(longest_silence, run)
			else:
				run = 0
	print("[o195] real deck shuffle: steps=1500 songs_started=%d scratched_plays=%d leaks=%d silent_ticks=%d longest_silence_ticks=%d distinct=%d" % [
		started.size(), scratches, leaks.size(), silent_ticks, longest_silence, _distinct(started)])
	assert_lte(longest_silence, 2, "only a seam's worth of quiet (<= 0.5 s) between shuffled songs")
	assert_eq(leaks.size(), 0, "the deck never starts a locked song: %s" % str(leaks.slice(0, 3)))
	assert_gt(started.size(), 1000)
	assert_gt(scratches, 5, "scratched discs really played in the run")
	d.set_context("none")


func test_real_deck_one_and_two_songs_no_stall() -> void:
	Tunes.file_override = {}
	# 1 song (the main theme only).
	GameState.flags = _profile([])
	assert_eq(Tunes.found(), [Tunes.main_id()] as Array[String])
	var d: Node = _deck()
	var started: Array = []
	d.song_started.connect(func(id: String) -> void: started.append(id))
	d.set_radio(Tunes.SHUFFLE)
	var silent: int = 0
	for cycle: int in 5:
		d._slot[d._main]["t"] = float(d._slot[d._main]["len"]) - 4.5
		for i: int in 40:  # 10 s: through the crossfade point and the end
			d.tick(0.25)
			if d.current() == "":
				silent += 1
	print("[o195] real deck, 1 song: starts=%d silent_ticks(0.25s)=%d" % [started.size(), silent])
	assert_eq(started.size(), 6, "the only song comes back after each end")
	assert_lte(silent, 5, "at most one quarter-second tick of quiet per repeat")
	# 2 songs.
	GameState.flags = _profile(["sunbaked"])
	started.clear()
	d.set_radio("")
	d.set_radio(Tunes.SHUFFLE)
	for cycle: int in 20:
		d._slot[d._main]["t"] = float(d._slot[d._main]["len"]) - 4.5
		for i: int in 8:
			d.tick(0.25)
	for i: int in range(1, started.size()):
		assert_ne(started[i], started[i - 1], "2 songs alternate")
	assert_gt(started.size(), 15)
	# 0 songs.
	Tunes.file_override[Tunes.main_id()] = false
	GameState.flags = _profile([])
	Tunes.file_override["sunbaked"] = false  # also no first CD to gate on
	d.set_radio("")
	d.set_radio(Tunes.SHUFFLE)
	var t0: int = Time.get_ticks_msec()
	for i: int in 400:
		d.tick(0.25)
	assert_eq(d.current(), "", "0 songs: silent")
	assert_false(bool(d.call("_wants_hush")), "0 songs: the synth score is not hushed (no silence bug)")
	assert_lt(Time.get_ticks_msec() - t0, 5000, "0 songs: no busy loop")
	d.set_context("none")


static func _distinct(a: Array) -> int:
	var seen: Dictionary = {}
	for x: Variant in a:
		seen[x] = true
	return seen.size()


# --- 6. The no-repeat window counts songs outside the pool ------------------------------------

## A scratched disc, a story moment or a title song sits in the deck's memory but not in the
## Shuffle's pool. It still uses one place of the no-repeat window, so with 3-5 owned songs the
## song heard just before it may come straight back. Measured, not asserted as a defect.
func test_window_spent_on_songs_outside_the_pool() -> void:
	_all_files()
	GameState.flags = _profile(["sunbaked", "morning_shift"])  # 3 with the main theme
	var pool: Array[String] = Tunes.found()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var again: int = 0
	var n: int = 3000
	for i: int in n:
		var recent: Array = [pool[1], pool[2], pool[0], "harbor_lights"]  # last owned: pool[0]
		if Tunes.pick_any(recent, rng) == pool[0]:
			again += 1
	print("[o195] window after an outside song: N=3, last owned song picked again %d/%d (%.2f)" % [again, n, float(again) / n])
	# Base 6762a034: about 1/3 (the window of 1 is spent on the outside song). With the O195 diff: 0.
	assert_lt(again, n / 2, "never worse than a fresh draw")
