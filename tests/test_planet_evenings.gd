extends GutTest
## The evenings of the later planets (docs/EVENINGS.md): a planet's own file goes over Verdance's numbers and
## never over Verdance itself, its script is asked, and each evening of each planet that has them can be begun
## once, ends, and leaves its photo. Verdance's own are in tests/test_fun_parties.gd.

const LATER: Array[String] = ["ochre", "tidewell", "rime", "anvil"]

var _flags: Dictionary
var _stats: Dictionary
var _money: Dictionary


class TryAct extends EveningAct:
	var begun: int = 0
	var steps: int = 0
	var last_t: float = 0.0

	func place(k: int, _n: int) -> Array:
		return [Vector3(k, 0, -1), Vector3.RIGHT]

	func begin() -> void:
		begun += 1

	func step(_delta: float, t: float, _dance: float) -> void:
		steps += 1
		last_t = t


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_money = GameState.currencies.duplicate()
	GameState.flags = {}
	TownEvenings._cfgs = {}


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _money
	TownEvenings._cfgs = {}


## An evening of a base with nobody near, not running by itself.
func _evening(planet: String, site: int) -> TownEvenings:
	var e := TownEvenings.new()
	e.world = autofree(Node.new())
	e.planet = planet
	e.hub_index = site
	e.def = TownEvenings.town(site, planet)
	add_child_autofree(e)
	e.set_process(false)
	return e


## The same with its things and its robots up, as when Lumi has come near.
func _up(planet: String, site: int, robots: int) -> TownEvenings:
	var e := _evening(planet, site)
	e.trace = e.act.trace(str(e.def["caption"]), TownEvenings.cfg(planet)["flags"], robots)
	e.add_child(e.trace)
	e._photo().visible = false
	e.party = e.act.party()
	e.add_child(e.party)
	e._anchor = Node3D.new()
	e._anchor.position = e.act.use_at()
	e.party.add_child(e._anchor)
	for k: int in robots:
		e._put_robot([["scoopie", "haulbug"][k % 2], 0])
	return e


# --- The shared half -----------------------------------------------------------------------------

func test_verdance_is_as_it_was() -> void:
	assert_eq(TownEvenings.cfg(), Economy.read_json(TownEvenings.PATH), "its own file and nothing else")
	assert_true(TownEvenings.has("verdance"))
	var e := _evening("verdance", 9)
	assert_eq(e.act.get_script(), EveningAct, "in the shared manner")
	assert_eq(e.act.rooms(), [TownEvenings.ROOM, TownEvenings.ROOM_TIGHT])
	assert_eq(e.act.tune(), StorySfx.music_box())
	TownEvenings.note(9, 0.5)
	assert_true(TownEvenings.peek(9)["half_due"], "the washing line at half")
	assert_false(TownEvenings.waiting(9), "the party only when all of it is clean")
	assert_eq(TownEvenings.status(9, "verdance"), "")
	TownEvenings.note(9, 1.0)
	assert_eq(TownEvenings.status(9, "verdance"), tr("All clean. The crew is waiting for you."))


func test_a_planet_without_the_file_has_none() -> void:
	assert_false(TownEvenings.has("nowhere"))
	TownEvenings.note(0, 1.0, "nowhere")
	assert_true(GameState.flags.is_empty(), "nothing is written")
	assert_eq(TownEvenings.status(0, "nowhere"), "")


func test_a_planets_file_goes_over_the_shared_numbers() -> void:
	var c: Dictionary = Economy.read_json(TownEvenings.PATH)
	c.merge({"party_at": 0.4, "cubes": 100, "towns": {"bench_cut": {"call": "a", "prompt": "b", "juno": "c", "caption": "d"}}}, true)
	TownEvenings._cfgs = {"ochre": c}
	assert_eq(TownEvenings.cfg("ochre")["robots"], TownEvenings.cfg()["robots"], "what it leaves out is Verdance's")
	assert_true(TownEvenings.town(9, "ochre").is_empty(), "Verdance's towns are not on it")
	TownEvenings.note(2, 1.0, "ochre")
	assert_true(GameState.flags.is_empty(), "a base without an evening")
	TownEvenings.note(3, 0.39, "ochre")
	assert_true(GameState.flags.is_empty())
	TownEvenings.note(3, 0.4, "ochre")
	assert_true(TownEvenings.waiting(3))
	assert_false(TownEvenings.peek(3).has("half_due"), "no washing line without one in the file")
	assert_eq(TownEvenings.status(3, "ochre"), tr("The crew is waiting for you."), "not all clean")
	var before: float = GameState.get_currency("cubes").to_float()
	assert_true(TownEvenings.finish(3, "ochre"))
	assert_almost_eq(GameState.get_currency("cubes").to_float() - before, 100.0 * _trade(), 0.5)
	assert_false(TownEvenings.finish(3, "ochre"), "once")


## What award_scaled_cubes makes of one cube here.
func _trade() -> float:
	var before: float = GameState.get_currency("cubes").to_float()
	GameState.award_scaled_cubes(1000.0)
	return (GameState.get_currency("cubes").to_float() - before) / 1000.0


func test_no_party_in_a_storm() -> void:
	var was: WindStorm = WindStorm.live
	var storm: WindStorm = autofree(WindStorm.new())  # not in the world: only its weather is asked
	storm.weather = autofree(PlanetWeather.new())
	WindStorm.live = null
	assert_false(TownEvenings.stormy(), "a planet without storms")
	WindStorm.live = storm
	assert_false(TownEvenings.stormy(), "calm air")
	storm.weather.coming = "sand_drift"
	assert_true(TownEvenings.stormy(), "from the first word of it")
	storm.weather.coming = ""
	storm.weather._spells = {"sand_drift": {"storm": {}}, "haze": {}}
	storm.weather.spell = "sand_drift"
	assert_true(TownEvenings.stormy(), "while it blows")
	storm.weather.spell = "haze"
	assert_false(TownEvenings.stormy(), "other weather is no storm")
	WindStorm.live = was


func test_the_script_is_asked() -> void:
	var e := _evening("verdance", 9)
	var act := TryAct.new()
	act.eve = e
	act.def = e.def
	e.act = act
	TownEvenings.note(9, 1.0)
	e.trace = act.trace("x", TownEvenings.cfg()["flags"], 4)
	e.add_child(e.trace)
	e.party = act.party()
	e.add_child(e.party)
	e._anchor = Node3D.new()
	e.party.add_child(e._anchor)
	e._put_robot(["scoopie", 0])
	e._put_robot(["haulbug", 0])
	assert_eq(e.robots[1].position, Vector3(1, 0, -1), "it says where they stand")
	e.use()
	e.use()
	assert_eq(act.begun, 1, "E begins it once")
	e._process(0.1)
	assert_eq(act.steps, 1)
	assert_almost_eq(act.last_t, 0.1, 0.001)


# --- Every planet's own --------------------------------------------------------------------------

func test_every_planets_file_is_whole() -> void:
	var said: Array = []
	for pid: String in LATER:
		if PlanetFiles.path_of(pid, "evenings.json") == "":
			continue
		var c: Dictionary = TownEvenings.cfg(pid)
		var ids: Array = HubPlan.entries(pid).map(func(e: Dictionary) -> String: return str(e["id"]))
		assert_true(TownEvenings.has(pid), pid)
		assert_lte(int(c["cubes"]), 700, "%s: no more than a curiosity pays" % pid)
		assert_eq((c["robots"] as Array).size(), 4, "%s: one number for each quality preset" % pid)
		if c.has("script"):
			assert_true(ResourceLoader.exists(str(c["script"])), str(c["script"]))
		for id: String in c["towns"]:
			var d: Dictionary = c["towns"][id]
			assert_true(id in ids, "%s is a base of %s" % [id, pid])
			assert_true(str(d["prompt"]).begins_with("E   "), id)
			assert_true(d.has("call") or float(c.get("party_at", 1.0)) >= 1.0, "%s says how it begins" % id)
			assert_eq(d.has("line"), d.has("half"), "%s: the washing line and its words" % id)
			for a: Variant in d.get("at", []):
				assert_true(a is Array and (a as Array).size() == 3, "%s: [x, z, yaw]" % id)
			for k: String in ["call", "juno", "half", "caption"]:
				if not d.has(k):
					continue
				var line: String = d[k]
				assert_between(line.length(), 8, 110, "%s %s" % [id, k])
				assert_false(line in said, "%s is said once" % line)
				assert_false(line.contains("—") or line.contains(" - "), line)
				said.append(line)


func test_every_evening_plays_once_and_ends() -> void:
	for pid: String in LATER:
		for e: Dictionary in HubPlan.entries(pid):
			var site: int = int(e["site"])
			if TownEvenings.town(site, pid).is_empty():
				continue
			var id: String = str(e["id"])
			GameState.flags = {}
			TownEvenings.note(site, 1.0, pid)
			var most: Array = TownEvenings.cfg(pid)["robots"]
			var evening := _up(pid, site, int(most[-1]))
			var draws: int = 0
			for n: Node3D in [evening.trace, evening.party]:
				for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
					if not _of_a_robot(g, evening):
						draws += 1
				for l: Node in n.find_children("*", "Light3D", true, false):
					if not _of_a_robot(l, evening):
						assert_false((l as Light3D).shadow_enabled, "%s: no lamp here throws shadows" % id)
			assert_lt(draws, 48, "%s: a handful of draws" % id)
			evening.use()
			assert_eq(evening.dance_t, 0.0, "%s begins" % id)
			for k: int in ceili(float(TownEvenings.cfg(pid)["dance_s"]) / 0.1) + 5:
				evening._process(0.1)
			assert_lt(evening.dance_t, 0.0, "%s ends" % id)
			assert_true(evening._photo().visible, "%s: the photo stays" % id)
			assert_false(Audio._hush_by.has("evening"), "%s: the game's music is back" % id)
			for h: Node3D in evening.robots:
				assert_true(h.position.is_finite() and h.position.length() < 12.0, "%s: the robots are still there" % id)
			evening.use()
			assert_lt(evening.dance_t, 0.0, "%s comes once" % id)
			GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
			TownEvenings.note(site, 1.0, pid)
			assert_false(TownEvenings.waiting(site), "%s does not come back after a load" % id)
			evening.queue_free()
			await get_tree().process_frame


func _of_a_robot(n: Node, e: TownEvenings) -> bool:
	return e.robots.any(func(h: Node3D) -> bool: return h.is_ancestor_of(n))
