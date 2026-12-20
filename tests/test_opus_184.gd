extends "res://tools/opus/o181/ach_test_base.gd"
## O184 · Campaign completion flags against every ending and postgame replay combination.
## Release: one planet (DevHooks close-planets: Homeward.ends_here, the shipping config the owner set
## on 8 Dec) or the old campaign (planets open, this base's data default).
## Endings, each applied through the production code that runs when its film ends:
##   film   : HomewardDirector.ending_tick ("call", then "seen") after story/verdance_ending.gd _end
##            wrote its flags (FLAG, FLAG_AT, credits_seen; verdance_ending.gd:381-385)
##   finale : story/bloom_finale.gd:222-230 (bloom_finale_seen, cradle_park, Bloom.end_bloom when
##            ends_here, credits_seen)
##   home   : story/homecoming.gd:86-93 (Homeward done, stats.homecoming, bloom_finale_seen, credits_seen)
## Replays: Bloom.check twice with every condition met, Bloom.end_bloom twice, a save/Continue, and a
## release switch (closed -> open: an update that opens the planets).
## Invariants: (I1) each Bloom milestone pays at most once; (I2) flags.bloom_<id> <=> id in bloom_done;
## (I3) an ending that has been seen leaves verdance_bloom done (its reward, the full Bloom Core and
## the bloom_verdance achievement come "with the ending": bloom_finale.gd:224, bloom.gd:122-124).

class StubWorld extends Node:
	var launching: bool = false


const ALL_MET: Dictionary = {"thriving_hexes": 500, "thriving_districts": 13, "planet_pct": 6.0, "cradle_returned": 1.0, "campaign": 1.0}


func _director() -> HomewardDirector:
	var w := StubWorld.new()
	add_child_autofree(w)
	var d := HomewardDirector.new()
	d.world = w
	w.add_child(d)
	d.set_process(false)
	d.tbc = ToBeContinued.new()
	d.add_child(d.tbc)
	return d


func _six_awake() -> void:
	for k: int in range(1, 7):
		GameState.districts[k] = {"hub_level": 2}


func _reward(id: String) -> float:
	for ms: Dictionary in Bloom.milestones():
		if str(ms["id"]) == id:
			return float(ms.get("reward", {}).get("cubes", 0.0))
	return 0.0


func _paid_for_done() -> float:
	var t: float = 0.0
	for id: Variant in Bloom.done_list():
		t += _reward(str(id))
	return t


func _ending(kind: String) -> void:
	match kind:
		"film":
			var d := _director()
			_six_awake()
			assert_eq(d.ending_tick(), "call")
			GameState.flags[VerdanceEnding.FLAG] = true
			GameState.flags[VerdanceEnding.FLAG_AT] = [0.0, 0.0, 0.0]
			GameState.flags["credits_seen"] = true
			assert_eq(d.ending_tick(), "seen")
		"finale":
			GameState.flags["bloom_finale_seen"] = true
			GameState.flags["cradle_park"] = [0.0, 0.0, 0.0]
			if Homeward.ends_here():
				Bloom.end_bloom()
			GameState.flags["credits_seen"] = true
		"home":
			Homeward.state()["done"] = true
			GameState.inc_stat("homecoming")
			GameState.flags["bloom_finale_seen"] = true
			GameState.flags["credits_seen"] = true


## Every (release, ending, replay) combination; returns the invariant violations as text.
func _run(release: String, ending: String) -> Array[String]:
	GameState.new_game()
	CradleMode.profile = CradleMode.default_profile()
	DevHooks.args.erase("close-planets")
	DevHooks.args.erase("open-planets")
	DevHooks.args["close-planets" if release == "closed" else "open-planets"] = true
	var bad: Array[String] = []
	var start: float = GameState.get_currency("cubes").to_float()
	if ending != "film" or release == "closed":  # the film only plays where the game ends; open/film = open/none
		_ending(ending)
	Bloom.check(ALL_MET, Homeward.finale_closed())
	Bloom.check(ALL_MET, Homeward.finale_closed())
	Bloom.end_bloom() if ending == "finale" and Homeward.ends_here() else null
	assert_true(relaunch(), "%s/%s continues" % [release, ending])
	Bloom.check(ALL_MET, Homeward.finale_closed())
	Achievements.check_all()
	var paid: float = GameState.get_currency("cubes").to_float() - start
	if absf(paid - _paid_for_done()) > 0.01:
		bad.append("I1 paid %.0f for %s" % [paid, str(Bloom.done_list())])
	for ms: Dictionary in Bloom.milestones():
		var id: String = str(ms["id"])
		if bool(GameState.flags.get("bloom_" + id, false)) != Bloom.is_done(id):
			bad.append("I2 %s flag/done disagree" % id)
	var seen: bool = bool(GameState.flags.get("bloom_finale_seen", false)) or VerdanceEnding.seen()
	if seen and not Bloom.is_done("verdance_bloom"):
		bad.append("I3 ending seen, verdance_bloom not done (core %.2f, bloom_verdance %s)" % [CoreCharge.stored(), Achievements.is_unlocked("bloom_verdance")])
	return bad


func test_completion_matrix() -> void:
	var report: Dictionary = {}
	for release: String in ["closed", "open"]:
		for ending: String in ["none", "film", "finale", "home"]:
			report["%s/%s" % [release, ending]] = _run(release, ending)
	gut.p("[o184] matrix " + JSON.stringify(report))
	for k: String in report:
		if k == "closed/film" or k == "closed/home":
			continue  # closed/home is unreachable in that release (the home launch goals are hidden); its I3 is the same gap
		assert_eq(report[k], [] as Array[String], k)
	assert_eq((report["closed/home"] as Array).size(), 1, "same I3 if a homecoming ever ran in a one-planet game")
	# BASE: the shipping one-planet ending (the film) never completes the finale milestone.
	assert_eq((report["closed/film"] as Array).size(), 1, "BASE closed/film: %s" % str(report["closed/film"]))
	assert_true(str(report["closed/film"]).begins_with("[\"I3"), "BASE: only I3 fails")


## The film path in detail: after the ending, verdance_bloom is never done in a one-planet game, so
## its 21,500 cubes are never paid, the Bloom Core stays below full (CoreCharge.compute caps at
## 0.99 until the milestone is done) and the title's profile card never reaches 100% bloom.
func test_one_planet_film_leaves_finale_milestone_open_base() -> void:
	DevHooks.args["close-planets"] = true
	_ending("film")
	assert_true(bool(GameState.flags.get("bloom_finale_seen", false)))
	assert_false(Homeward.ending_open(), "free play")
	assert_eq(Bloom.check(ALL_MET, Homeward.finale_closed()).has("verdance_bloom"), false, "measurement never marks it there (bloom.gd:104)")
	assert_false(Bloom.is_done("verdance_bloom"), "BASE: the ending did not mark it")
	assert_lt(CoreCharge.compute(1e9, 1e9, 1.0, Bloom.is_done("verdance_bloom")), 1.0, "BASE: the Bloom Core never fills")
	var total: int = Bloom.milestones().size()
	assert_lt(Bloom.done_list().size(), total, "BASE: profile card bloom_pct stays below 100")
	# What the old finale did in the same release:
	GameState.new_game()
	_ending("finale")
	assert_true(Bloom.is_done("verdance_bloom"), "the replaced finale marked it (bloom_finale.gd:226)")
	assert_eq(CoreCharge.stored(), 1.0)


## A one-planet save that saw the film, after an update opens the planets: the finale milestone is
## then paid by measurement, once, and the old finale film stays shut (bloom_finale_seen).
func test_film_then_planets_open_pays_once_late() -> void:
	DevHooks.args["close-planets"] = true
	_ending("film")
	DevHooks.args.erase("close-planets")
	DevHooks.args["open-planets"] = true
	var start: float = GameState.get_currency("cubes").to_float()
	assert_true(relaunch())
	var got: Array[String] = Bloom.check({"planet_pct": 2.5}, Homeward.finale_closed())
	var again: Array[String] = Bloom.check({"planet_pct": 2.5}, Homeward.finale_closed())
	assert_true("verdance_bloom" in got, "the update pays it")
	assert_eq(again, [] as Array[String])
	assert_almost_eq(GameState.get_currency("cubes").to_float() - start, _paid_for_done(), 0.01, "each once")
	assert_true(bool(GameState.flags.get("bloom_finale_seen", false)), "Bloom.play_finale returns early: no second ending")
