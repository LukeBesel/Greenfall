extends GutTest
## [F127] The way home from a far base with an empty wallet.
## Runs the game's own rocket list (OrbitSites.destinations, HubPlan, RocketTiers)
## and its picker over every visited/woken state of a planet's bases, with the
## rocket standing at each far base and no cubes or Parts, and asks one thing:
## is Home the first row, open, and does pressing Fly hand Home back?
## The flight itself is flown in the real game by tools/fable/f127/home_probe.gd.

const PLANETS: Array[String] = ["verdance", "ochre", "tidewell", "rime", "anvil"]
const EXHAUSTIVE_UP_TO: int = 9  # far bases: 3^9 states
const SAMPLES: int = 800

class World extends Node3D:
	var orbit: SliceOrbit

var _save: Dictionary
var _planet_id: String
var _world: World
var _sites: OrbitSites
var _home: int
var _far: Array[int]


func before_each() -> void:
	_save = GameState.to_dict()
	_planet_id = PlanetCfg.current
	GameState.new_game()


func after_each() -> void:
	if is_instance_valid(_world):
		_world.free()
	PlanetCfg.current = _planet_id
	GameState.from_dict(_save)


## A small globe with one site per base of the planet's plan. The list code
## reads only site positions, the plan and the saved base state.
func _make(planet: String) -> void:
	PlanetCfg.current = planet
	_home = -1
	_far = []
	var top := 0
	for e: Dictionary in HubPlan.entries(planet):
		var s := int(e["site"])
		top = maxi(top, s)
		if HubPlan.is_home(planet, s):
			_home = s
		else:
			_far.append(s)
	_world = World.new()
	get_tree().root.add_child(_world)
	_world.orbit = autofree(SliceOrbit.new())
	_world.orbit.w = _world
	_sites = autofree(OrbitSites.new())
	_sites.so = _world.orbit
	_world.orbit.sites = _sites
	var sm: SiteManager = autofree(SiteManager.new())
	_sites.sm = sm
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	_world.orbit.globe = globe
	var grid := SphereGrid.for_hex_size(5, 10.0)
	globe.grid = grid
	globe.terrain = SphereTerrain.new(grid, 7)
	globe.cells = SphereCells.new(grid.cell_count())
	var yards: Array[Dictionary] = []
	for i: int in top + 1:
		# Spread the bases over the globe (golden-angle spiral).
		var y := 1.0 - 2.0 * (float(i) + 0.5) / float(top + 1)
		var r := sqrt(maxf(0.0, 1.0 - y * y))
		var a := 2.399963 * float(i)
		var c := grid.cell_at(Vector3(r * cos(a), y, r * sin(a)))
		yards.append({"cell": c, "transform": Transform3D(Basis.IDENTITY, grid.centers[c])})
	sm.setup(globe, planet, yards)


func _empty_wallet() -> void:
	for id: String in GameState.currencies:
		GameState.currencies[id] = BigNum.zero()


## state[j] for far base j: 0 unvisited, 1 visited, 2 woken.
func _apply(state: PackedByteArray, rocket_at: int, tier: int) -> void:
	var plan := {}
	for j: int in _far.size():
		if state[j] > 0:
			plan[str(_far[j])] = {"seen": true, "woken": state[j] == 2}
	GameState.orbit["hub_plan"] = plan
	GameState.orbit["rocket_site"] = rocket_at
	GameState.orbit["rocket_owned"] = true
	GameState.flags["rocket_tier"] = tier


## "" when Home is the first row and open, else what is wrong.
func _home_fault(rows: Array) -> String:
	for j: int in rows.size():
		var e: Dictionary = rows[j]
		if int(e["site"]) == _home:
			if str(e.get("locked", "")) != "":
				return "home is locked: " + str(e["locked"])
			return "" if j == 0 else "home is row %d" % j
	return "home is not in the list (%d rows)" % rows.size()


## Every state (or `samples` random ones) x the first and last rocket tier x
## the far bases the rocket has landed at (every_base: all of them, else one,
## a different one each state). Returns {states, lists, locked_rows, faults}.
func _search(planet: String, samples: int, rng: RandomNumberGenerator, every_base: bool = true) -> Dictionary:
	_make(planet)
	_empty_wallet()
	var n := _far.size()
	var out := {"states": 0, "lists": 0, "locked_rows": 0, "faults": []}
	var exhaustive := samples <= 0 and n <= EXHAUSTIVE_UP_TO
	var total := int(pow(3.0, float(n))) if exhaustive else samples
	var state := PackedByteArray()
	state.resize(n)
	for k: int in total:
		var code := k
		for j: int in n:
			if exhaustive:
				state[j] = code % 3
				code /= 3
			else:
				state[j] = rng.randi_range(0, 2)
		out["states"] += 1
		var landed: Array[int] = []  # the rocket only stands where Lumi has landed
		for j: int in n:
			if state[j] > 0:
				landed.append(j)
		if not every_base and not landed.is_empty():
			landed = [landed[k % landed.size()]]
		for tier: int in [1, RocketTiers.max_tier()]:
			for j: int in landed:
				_apply(state, _far[j], tier)
				var rows := _sites.destinations()
				out["lists"] += 1
				for e: Dictionary in rows:
					if e.has("locked"):
						out["locked_rows"] += 1
				var fault := _home_fault(rows)
				if fault != "" and (out["faults"] as Array).size() < 5:
					(out["faults"] as Array).append("%s rocket at %d tier %d state %s: %s" % [planet, _far[j], tier, str(state), fault])
	for id: String in GameState.currencies:
		assert_true((GameState.currencies[id] as BigNum).is_zero(), "asking for the list costs no " + id)
	return out


func test_home_is_first_and_open_from_every_far_base_of_verdance() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 127
	# All 3^9 states with the rocket at one landed base each, then a sample
	# of states with the rocket at every landed base.
	var res := _search("verdance", 0, rng, false)
	gut.p("[f127] verdance, all states: %d states, %d lists, %d locked rows (never home), faults %s" % [res.states, res.lists, res.locked_rows, str(res.faults)])
	assert_eq(res.states, 19683)
	assert_eq(res.faults, [], "home is always the first open row")
	assert_gt(int(res.locked_rows), 0, "the search reached states where other bases are locked")
	_world.free()
	res = _search("verdance", 1500, rng)
	gut.p("[f127] verdance, every landed base: %d states, %d lists, %d locked rows, faults %s" % [res.states, res.lists, res.locked_rows, str(res.faults)])
	assert_eq(res.faults, [], "home is always the first open row")


func test_home_is_first_and_open_on_the_later_planets() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 127
	for planet: String in PLANETS.slice(1):
		var res := _search(planet, SAMPLES, rng)
		gut.p("[f127] %s: %d states, %d lists, %d locked rows, faults %s" % [planet, res.states, res.lists, res.locked_rows, str(res.faults)])
		assert_eq(res.faults, [], planet + ": home is always the first open row")
		assert_gt(int(res.lists), 0)
		_world.free()


## The picker the player sees: with the rocket at each far base, a wallet at
## zero and every other base locked by the rocket's tier, Home's Fly button
## is enabled and hands the home site to the hop.
func test_the_picker_lets_an_empty_wallet_fly_home() -> void:
	_make("verdance")
	_empty_wallet()
	var state := PackedByteArray()
	state.resize(_far.size())
	state.fill(1)
	state[0] = 2
	state[1] = 2  # home + 2 woken: Mk I is at its limit, the rest show "Upgrade the rocket first"
	var p := RocketPicker.new()
	add_child_autofree(p)
	p.entries_fn = _sites.destinations
	watch_signals(p)
	for at: int in _far:
		_apply(state, at, 1)
		assert_true(HubPlan.at_limit("verdance"))
		p.open()
		var fly: Array = p._list.find_children("*", "Button", true, false)
		assert_eq(fly.size(), _far.size(), "one row per other base")
		var home_fly := fly[0] as Button
		assert_false(home_fly.disabled, "Fly home is enabled with the rocket at site %d" % at)
		assert_eq(p._first, home_fly, "and it is where the selection starts")
		home_fly.pressed.emit()
		assert_signal_emitted_with_parameters(p, "picked", [_home])
		assert_false(p.is_open)
		await wait_frames(2)  # the closed list frees its rows


## The search does notice a missing way home: the list drops any site that
## the globe's base map (_site_hub) does not name, home included.
func test_the_search_reports_a_list_without_home() -> void:
	_make("verdance")
	var state := PackedByteArray()
	state.resize(_far.size())
	state.fill(1)
	_apply(state, _far[0], 1)
	assert_eq(_home_fault(_sites.destinations()), "")
	for s: int in _far:
		_sites._site_hub[s] = s
	assert_string_contains(_home_fault(_sites.destinations()), "home is not in the list")
