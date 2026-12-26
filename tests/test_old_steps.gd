extends GutTest
## Every story step that ever existed (tests/fixtures/old_steps.json, collected from git history), on
## every planet: a save parked on it, with everything before it really done, opens in today's story on
## a job that exists, was not done and can be finished, skips nothing it had not done, and plays on to
## the end. Reads today's data, so a later change of a route is checked against all old ones too.

const OLD: String = "res://tests/fixtures/old_steps.json"
const MARKS: Array[String] = ["objectives_v2", "objectives_v3", "objectives_v4", "objectives_v5", "objectives_journey"]

var _saved: Array
var _history: Dictionary


class Crew extends Node:
	var crew: Dictionary = {}
	func count(type_id: String) -> int:
		return int(crew.get(type_id, 0))
	func robot_total() -> int:
		var n: int = 0
		for k: String in crew:
			n += int(crew[k])
		return n


class Yard extends Node:
	var fleet: Node


## The card with the two things a unit test has no globe for: the cleaned share and the builds.
class Card extends Objectives:
	var pct: float = 0.0
	var builds: Dictionary = {}
	func value_of(def: Dictionary) -> float:
		match str(def.get("type", "stat")):
			"planet_pct":
				return pct
			"build":
				return 1.0 if builds.has(str(def["key"])) else 0.0
		return super(def)


func before_all() -> void:
	_history = JSON.parse_string(FileAccess.get_file_as_string(OLD))


func before_each() -> void:
	_saved = [GameState.flags, GameState.stats, GameState.orbit, GameState.upgrades, GameState.world,
		HubPlan.active_planet, PlanetCfg.current, CradleMode.profile]
	CradleMode.profile = CradleMode.default_profile()


func after_each() -> void:
	GameState.flags = _saved[0]
	GameState.stats = _saved[1]
	GameState.orbit = _saved[2]
	GameState.upgrades = _saved[3]
	GameState.world = _saved[4]
	HubPlan.active_planet = _saved[5]
	PlanetCfg.current = _saved[6]
	CradleMode.profile = _saved[7]
	HubPlan.reload()


func _fresh(planet: String) -> Card:
	PlanetCfg.current = planet
	HubPlan.active_planet = planet
	GameState.flags = {"onboard_brief": true, "songs": {"first_cd": true, "found": [], "scratched": []}, "research_grant_v9": true}
	GameState.stats = {}
	GameState.orbit = {"hub_plan": {"0": {"seen": true, "base": 0}}}
	GameState.upgrades = {}
	GameState.world = {"hub_level": 1}
	var card: Card = autofree(Card.new())
	var yard: Yard = autofree(Yard.new())
	yard.fleet = autofree(Crew.new())
	card.world = yard
	card.chain = PlanetSteps.objectives(Economy.read_json(Objectives.PATH)["objectives"], planet)
	card.revealed = true
	return card


func _ids(card: Objectives) -> Array[String]:
	var out: Array[String] = []
	for d: Dictionary in card.chain:
		out.append(str(d["id"]))
	return out


## Does the job of a step, the way the game records it. False: nobody can do it any more.
func _do(card: Card, d: Dictionary, planet: String) -> bool:
	var key: String = str(d.get("key", ""))
	var n: float = float(d.get("target", 1))
	match str(d.get("type", "stat")):
		"stat":
			if key in ["hubs_seen", "hubs_woken"]:
				var order: int = int(str(d["id"]).get_slice("_", 2))
				for e: Dictionary in HubPlan.entries(planet):
					if int(e["order"]) == order:
						HubPlan.state(int(e["site"])).merge({"seen": true, "woken": key == "hubs_woken"}, true)
			elif key == "rocket_tier":
				GameState.flags["rocket_tier"] = maxi(int(GameState.flags.get("rocket_tier", 1)), int(n))
			elif key == "treasures_found" and planet != "verdance":
				GameState.flags["treasures"] = Treasures.list(planet).slice(0, int(n)).map(func(t: Dictionary) -> String: return str(t["id"]))
			elif key == "cds_found" and planet != "verdance":
				GameState.flags["songs"]["found"] = Treasures.cds(planet).slice(0, int(n)).map(func(t: Dictionary) -> String: return str(t["cd"]))
			GameState.stats[key] = maxf(n, float(GameState.stats.get(key, 0.0)))
		"robot":
			var type: String = key if key != "any" else "scoopie"
			if not (Economy.robot_cfg["types"] as Array).any(func(r: Dictionary) -> bool: return str(r["id"]) == type):
				return false
			var crew: Dictionary = (card.world.get("fleet") as Crew).crew
			while card.value_of(d) < n:
				crew[type] = int(crew.get(type, 0)) + 1
		"upgrade":
			if not Economy.upgrade_defs.has(key) or (Economy.upgrade_max(key) >= 0 and Economy.upgrade_max(key) < int(n)):
				return false
			GameState.upgrades[key] = maxi(int(n), GameState.level_of(key))
		"hub_level":
			GameState.world["hub_level"] = maxi(int(n), int(GameState.world["hub_level"]))
		"tower":
			GameState.flags["signal_tower"] = maxi(int(n), int(GameState.flags.get("signal_tower", 0)))
		"bench":
			GameState.flags["bench_tier"] = maxi(int(n), BenchTiers.tier())
		"flag":
			GameState.flags[key] = true
		"core":
			GameState.flags["core_charge"] = n
		"planet_pct":
			card.pct = maxf(card.pct, n)
		"build":
			card.builds[key] = true
	return card.value_of(d) >= card.target_of(d)


## What Objectives._ready does to an old save's place, without the scene.
func _open(card: Card) -> int:
	card.step = int(GameState.flags.get("objective_step", 0))
	card._place_old_step()
	card._drop_zone_step()
	card._late_rocket_steps()
	card._drop_planting_steps()
	card._journey_steps()
	card._follow_route()
	card._catch_up()
	return card.step


## One old list, every step of it. The state of a player who did steps 0 to at-1 grows with `at`.
## Returns how many places it looked at.
func _walk(planet: String, before: Array[String], marks: Array, routes: Array, where: String) -> int:
	var card := _fresh(planet)
	var now := _ids(card)
	var played: Dictionary = {}  # today's step -> true: the story was played to its end from here
	var n: int = 0
	for at: int in before.size() + 1:
		if at > 0:
			var i: int = now.find(before[at - 1])
			if i >= 0 and not _do(card, card.chain[i], planet):
				fail_test("%s: '%s' can't be done any more" % [where, before[at - 1]])
		var done := _keep(card)
		for route: bool in routes:
			for m: String in marks:
				GameState.flags[m] = true
			GameState.flags["objective_step"] = at
			if route:
				GameState.flags["route_ids"] = Array(before)
			_check(card, now, planet, before, at, played, "%s on '%s'%s" % [where, before[at] if at < before.size() else "all done",
				"" if route or planet == "verdance" else " (no step ids in the save)"])
			_put(card, done)
			n += 1
	return n


func _keep(card: Card) -> Dictionary:
	return {"flags": GameState.flags.duplicate(true), "stats": GameState.stats.duplicate(true), "orbit": GameState.orbit.duplicate(true),
		"upgrades": GameState.upgrades.duplicate(), "world": GameState.world.duplicate(true), "crew": (card.world.get("fleet") as Crew).crew.duplicate(),
		"pct": card.pct, "builds": card.builds.duplicate()}


func _put(card: Card, k: Dictionary) -> void:
	GameState.flags = k["flags"].duplicate(true)
	GameState.stats = k["stats"].duplicate(true)
	GameState.orbit = k["orbit"].duplicate(true)
	GameState.upgrades = k["upgrades"].duplicate()
	GameState.world = k["world"].duplicate(true)
	(card.world.get("fleet") as Crew).crew = k["crew"].duplicate()
	card.pct = k["pct"]
	card.builds = k["builds"].duplicate()


func _check(card: Card, now: Array[String], planet: String, before: Array[String], at: int, played: Dictionary, where: String) -> void:
	var got: int = _open(card)
	if got < 0 or got > now.size():
		fail_test("%s: step %d of %d" % [where, got, now.size()])
		return
	var on: String = now[got] if got < now.size() else "(all done)"
	for id: String in before.slice(at):
		var i: int = now.find(str(OldOrders.RENAMED.get(id, id)))
		if i >= 0 and i < got and card.value_of(card.chain[i]) < card.target_of(card.chain[i]):
			fail_test("%s: opens on '%s', past '%s', which was never done" % [where, on, id])
	if on in before.slice(0, at):
		fail_test("%s: opens on '%s' again, which was done" % [where, on])
	# Save, quit, Continue: it stays.
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var again: int = _open(card)
	if again != got:
		fail_test("%s: a second load moves the card from '%s' to step %d" % [where, on, again])
	if played.has(got):
		return
	played[got] = true
	# And the story goes on from there to its end.
	var guard: int = 0
	while card.step < card.chain.size() and guard < 300:
		guard += 1
		if not _do(card, card.chain[card.step], planet):
			fail_test("%s: then '%s' can't be done" % [where, now[card.step]])
			return
		card._catch_up()
	if card.step < card.chain.size():
		fail_test("%s: the story stops at '%s'" % [where, now[card.step]])


func test_every_verdance_step_of_every_day() -> void:
	var n: int = 0
	for e: Dictionary in _history["verdance"]:
		var before: Array[String] = []
		before.assign(str(e["ids"]).split(" ", false))
		n += _walk("verdance", before, e["marks"], [false], "%s (%s)" % [e["commit"], e["date"]])
	assert_gt(n, 500, "%d old places on Verdance" % n)


## A route's list with "@3" (base 3's own steps) and "@rest" written out as the game wrote it that day.
func _expand(planet: String, ids: String) -> Array[String]:
	var list: Array = []
	for id: String in ids.split(" ", false):
		if id.begins_with("@"):
			var k: String = id.trim_prefix("@")
			list.append({"hubs": k} if k == "rest" else {"hub": int(k)})
		else:
			list.append({"id": id})
	var out: Array[String] = []
	for d: Dictionary in PlanetSteps.expand_own(list, planet):
		out.append(str(d["id"]))
	return out


func test_every_step_of_every_planets_route(planet: String = use_parameters(["tidewell", "rime", "ochre", "anvil"])) -> void:
	var n: int = 0
	for e: Dictionary in _history[planet]:
		var before := _expand(planet, str(e["ids"]))
		n += _walk(planet, before, MARKS, [true, false], "%s %s (%s)" % [planet, e["commit"], e["date"]])
	assert_gt(n, 100, "%d old places on %s" % [n, planet])


## Before 23 December a planet had Verdance's list with its own bases in it.
func test_every_step_from_before_the_planets_had_routes(planet: String = use_parameters(["tidewell", "rime", "ochre", "anvil"])) -> void:
	var n: int = 0
	for e: Dictionary in _history["verdance"]:
		if str(e["date"]) < "11-11":
			continue  # there was nothing to land on yet
		var before: Array[String] = []
		for id: String in str(e["ids"]).split(" ", false):
			if not PlanetSteps.is_hub_step({"id": id}):
				before.append(id)
			elif not before.has("hub_wake_2"):
				for d: Dictionary in PlanetSteps.steps_for(planet):
					before.append(str(d["id"]))
		n += _walk(planet, before, e["marks"], [false], "%s, list of %s (%s)" % [planet, e["commit"], e["date"]])
	assert_gt(n, 200, "%d old places on %s" % [n, planet])


## Anvil's bases changed places on 23 December while the list of ids stayed the same.
func test_bases_in_another_order_are_not_taken_for_each_other() -> void:
	var card := _fresh("anvil")
	var now := _ids(card)
	var at: int = now.find("hub_fly_9")
	for m: String in MARKS:
		GameState.flags[m] = true
	for d: Dictionary in card.chain.slice(0, at):
		_do(card, d, "anvil")
	# It woke seven bases, but the last of them stands at place 12 today, and place 8 still sleeps.
	var site := func(order: int) -> int:
		for e: Dictionary in HubPlan.entries("anvil"):
			if int(e["order"]) == order:
				return int(e["site"])
		return -1
	HubPlan.all_state().erase(str(site.call(8)))
	HubPlan.state(site.call(12)).merge({"seen": true, "woken": true}, true)
	GameState.flags["objective_step"] = at
	GameState.flags["route_ids"] = Array(now)
	_open(card)
	assert_eq(now[card.step], "hub_fly_8", "the base that still sleeps is asked for")
	_do(card, card.chain[card.step], "anvil")
	card._catch_up()
	_do(card, card.chain[card.step], "anvil")
	card._catch_up()
	assert_eq(now[card.step], "hub_fly_9", "and then the card is back where it was")


## Today's lists are in the fixture: whoever changes a route adds the new list to it.
func test_todays_lists_are_in_the_history() -> void:
	for planet: String in ["verdance", "tidewell", "rime", "ochre", "anvil"]:
		var list: Array = Economy.read_json(Objectives.PATH if planet == "verdance" else "res://data/planets/%s/route.json" % planet)["objectives"]
		var ids: Array[String] = []
		for d: Dictionary in list:
			ids.append(str(d["id"]) if d.has("id") else "@" + str(d["hubs"] if d.has("hubs") else int(d["hub"])))
		var known: bool = _history[planet].any(func(e: Dictionary) -> bool: return str(e["ids"]) == " ".join(ids))
		assert_true(known, "%s: add this list to tests/fixtures/old_steps.json: %s" % [planet, " ".join(ids)])


## A save of the 26 November line of builds: version 6 like the main line's, but its research still
## ran on the system clock. The project keeps the time it had left.
func test_the_other_version_6_keeps_its_research_running() -> void:
	var at: float = 1795700000.0
	var d: Dictionary = SaveManager.migrate({"version": 6, "saved_unix": at, "stats": {"time_played": 3000.0},
		"flags": {"research": {"done": [], "queue": [], "active": {"id": "salvage_logic", "start": at - 40.0, "dur": 100.0}},
			"rocket_ready_unix": at + 90.0}})
	var a: Dictionary = d["flags"]["research"]["active"]
	assert_almost_eq(float(a["start"]) + float(a["dur"]) - 3000.0, 60.0, 0.01, "60 s of play left, as when it was saved")
	assert_almost_eq(float(d["flags"]["rocket_ready_at"]), 3090.0, 0.01, "the rocket cells too")
	assert_false(d["flags"].has("rocket_ready_unix"))
	# The main line's version 6 is on the play clock already and stays as it is.
	var main: Dictionary = SaveManager.migrate({"version": 6, "saved_unix": at, "stats": {"time_played": 3000.0},
		"flags": {"research": {"done": [], "queue": [], "active": {"id": "salvage_logic", "start": 2960.0, "dur": 100.0}}}})
	assert_almost_eq(float(main["flags"]["research"]["active"]["start"]), 2960.0, 0.001)


## Edwin's six ledgers became logbooks on 23 December: four already found stay found. And every base
## job in the data keeps its id, or says what it is called now.
func test_a_half_done_base_job_goes_on_under_its_new_name() -> void:
	var d: Dictionary = SaveManager.migrate({"version": 7, "orbit": {"hub_plan": {"9": {"seen": true, "jobs": {"ledgers": {"spots": [1, 2, 3, 4, 5, 6], "done": [0, 1, 2, 3]}}}}}})
	PlanetCfg.current = "anvil"
	HubPlan.active_planet = "anvil"
	GameState.orbit = d["orbit"]
	var step: Dictionary = {}
	for s: Dictionary in HubPlan.chain("anvil", 9):
		if str(s.get("do", "")) == "job":
			step = s
	assert_eq(HubPlan.job_count(9, step), Vector2i(4, 6))
