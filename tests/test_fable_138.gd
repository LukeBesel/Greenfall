extends GutTest
## F138: Lumi and a crew cleaning a paint's host tile at once. The live rule
## (LumiStyle.find_paint through the real SliceOrbit.on_hex_clean) and the placed-find
## ledger (systems/fable/f138/paint_ledger.gd) under the same random traces on the real
## Verdance map.

const Sampler := preload("res://systems/fable/f136/paint_sampler.gd")
const Ledger := preload("res://systems/fable/f138/paint_ledger.gd")
const Map := preload("res://tools/fable/f136/verdance_map.gd")
const STEPS := [3, 14, 40]  # LumiStyle.find_paint

var map: RefCounted
var field: SphereField
var orbit: SliceOrbit
var tiles: Array[int] = []
var hosts := {}
var _saved: Array


func before_all() -> void:
	map = Map.new()
	map.build()
	field = map.field()
	for f: Dictionary in Sampler.place(map.grid, map.state, map.start, 4471, map.keep_clear):
		hosts[int(f["cell"])] = int(f["slot"])
	var dist: Dictionary = Sampler.walk_rings(map.grid, map.state, map.start, 10)
	var near: Array = []
	for c: int in dist:
		if map.state[c] == Sampler.JUNK and not map.keep_clear.has(c):
			near.append([int(dist[c]), c])
	near.sort()
	for t: Array in near:
		tiles.append(int(t[1]))


func after_all() -> void:
	map.free_map()


func before_each() -> void:
	_saved = [GameState.flags, GameState.stats, GameState.world, GameState.orbit, GameState.currencies,
		GameState._income_log, CradleMode.profile, PlanetCfg.current, GameState.districts]
	_reset()
	orbit = autofree(SliceOrbit.new())
	orbit.w = autofree(Node3D.new())
	orbit.globe = autofree(OrbitPlanet.new())
	orbit.globe.grid = map.grid
	orbit.globe.cells = field.cells
	orbit.globe.field = field


func after_each() -> void:
	GameState.flags = _saved[0]
	GameState.stats = _saved[1]
	GameState.world = _saved[2]
	GameState.orbit = _saved[3]
	GameState.currencies = _saved[4]
	GameState._income_log = _saved[5]
	CradleMode.profile = _saved[6]
	PlanetCfg.current = _saved[7]
	GameState.districts = _saved[8]


func _reset(glim: bool = false) -> void:
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.orbit = {}
	GameState.currencies = {}
	GameState._income_log = []
	CradleMode.profile = CradleMode.default_profile()
	PlanetCfg.current = "verdance"
	LockerCabinet.provision_landing_yard("verdance")
	if glim:
		Glim.set_found()  # hats can now take a clean ahead of a paint


func _reload(state: Dictionary) -> Dictionary:
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	GameState.orbit = JSON.parse_string(JSON.stringify(GameState.orbit))
	return JSON.parse_string(JSON.stringify(state))


func _earned() -> Array:
	var out: Array = []
	for key: Variant in GameState.flags.get("style_earned", []):
		if str(key).begins_with("swatch:"):
			out.append(str(key))
	return out


func _hats() -> int:
	return (Glim.st().get("owned", []) as Array).size() if Glim.is_found() else 0


## One random trace. Returns "" or the first broken rule.
func _trace(seed_value: int, glim: bool, log: Dictionary) -> String:
	_reset(glim)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var state := Ledger.fresh()
	var owned := {}
	var given: Array[String] = []
	var cleaned := {}
	var counted := 0  # first cleans Lumi saw that no hat took
	var order := tiles.duplicate()
	# Hosts early in most traces, so the interesting cases happen.
	for h: int in hosts:
		order.erase(h)
		order.insert(rng.randi_range(0, 50), h)
	var at := 0
	while at < order.size() and at < 90:
		var kind := rng.randi_range(0, 9)
		if kind == 0:
			state = _reload(state)
			continue
		if kind == 1 and not cleaned.is_empty():
			# Lumi walks onto a tile that is already clean.
			var keys: Array = cleaned.keys()
			var tile := int(keys[rng.randi_range(0, keys.size() - 1)])
			for id: String in Ledger.lumi_at(state, tile):
				given.append(Ledger.award(hosts, id, owned))
			continue
		var tile: int = order[at]
		at += 1
		# Who reports the clean: 2-4 Lumi, 5-6 a crew he can see, 7 a crew out of sight,
		# 8 both in one frame (Lumi first), 9 both in one frame (crew out of sight first).
		var calls: Array = [[false]] if kind <= 4 else [[false]] if kind <= 6 else [[true]] if kind == 7 else [[false], [false]] if kind == 8 else [[true], [false]]
		for call: Array in calls:
			var quiet: bool = call[0]
			var hats := _hats()
			var first: bool = not (GameState.orbit.get("hexes_paid", {}) as Dictionary).has(str(tile))
			orbit.on_hex_clean(tile, quiet, {} if kind <= 4 else {"bonus": 0.0})
			if first and not quiet and _hats() == hats:
				counted += 1
			cleaned[tile] = true
			for id: String in Ledger.host_cleaned(state, hosts, tile, not quiet):
				given.append(Ledger.award(hosts, id, owned))
			log["calls"] = int(log.get("calls", 0)) + 1
			if calls.size() == 2:
				log["double"] = int(log.get("double", 0)) + 1
		# Live rule.
		var earned := _earned()
		var want := 0
		for s: int in STEPS:
			want += int(counted >= s)
		if earned.size() != want:
			return "live rule: %d paints after %d counted cleans, expected %d" % [earned.size(), counted, want]
		for key: String in earned:
			if earned.count(key) > 1:
				return "live rule: %s owned twice" % key
		if int(GameState.flags.get("paint_search", 0)) != mini(counted, 40):
			return "live rule: counter %s, counted %d" % [str(GameState.flags.get("paint_search", 0)), counted]
		# Ledger.
		var bad := Ledger.audit(state, hosts, cleaned)
		if bad != "":
			return "ledger: " + bad
		for p: String in given:
			if p == "" or given.count(p) > 1:
				return "ledger: paint '%s' given %d times" % [p, given.count(p)]
	log["lying_seen"] = int(log.get("lying_seen", 0)) + int(not (state["lying"] as Dictionary).is_empty())
	# The end of every game: he walks over whatever still lies.
	for id: String in (state["lying"] as Dictionary).keys():
		for got: String in Ledger.lumi_at(state, int(state["lying"][id])):
			given.append(Ledger.award(hosts, got, owned))
	var host_cleaned := 0
	for h: int in hosts:
		host_cleaned += int(cleaned.has(h))
	if given.size() != host_cleaned:
		return "ledger: %d host tiles cleaned, %d paints in the end" % [host_cleaned, given.size()]
	log["hats"] = int(log.get("hats", 0)) + _hats()
	log["live_paints"] = int(log.get("live_paints", 0)) + _earned().size()
	log["ledger_paints"] = int(log.get("ledger_paints", 0)) + given.size()
	return ""


func test_random_traces_never_lose_or_double_a_paint() -> void:
	for glim: bool in [false, true]:
		var log := {}
		var bad: Array[String] = []
		for s: int in 150:
			var why := _trace(138000 + s, glim, log)
			if why != "":
				bad.append("seed %d: %s" % [138000 + s, why])
		gut.p("F138 %s: 150 traces, %s" % ["with hats" if glim else "no hats", log])
		assert_eq(bad, [] as Array[String])
		assert_gt(int(log.get("double", 0)), 100, "both-in-one-frame cases were exercised")
		assert_gt(int(log.get("lying_seen", 0)), 10, "finds left lying by crews were exercised")
		if glim:
			assert_gt(int(log.get("hats", 0)), 0, "hats did take cleans ahead of paints")


## The simultaneous case alone, through the real handler: Lumi's clean and the crew's
## report for the same tile in one frame, on the tile that carries the 3rd counted clean.
func test_both_at_once_on_the_paying_clean_gives_one_paint() -> void:
	for crew_first: bool in [false, true]:
		_reset()
		orbit.on_hex_clean(tiles[0])
		orbit.on_hex_clean(tiles[1])
		var third := tiles[2]
		if crew_first:
			orbit.on_hex_clean(third, false, {"bonus": 0.0})  # a crew in his sight
			orbit.on_hex_clean(third)
		else:
			orbit.on_hex_clean(third)
			orbit.on_hex_clean(third, false, {"bonus": 0.0})
		assert_eq(_earned(), ["swatch:copper"])
		assert_eq(int(GameState.flags["paint_search"]), 3)
		orbit.on_hex_clean(third)
		assert_eq(_earned(), ["swatch:copper"], "a third report changes nothing")


## What the live rule does when the crew is out of sight: the clean is not counted, so
## the paint moves to a later tile. Nothing is lost, nothing is left lying.
func test_out_of_sight_crews_delay_the_live_paint_and_leave_a_placed_one_lying() -> void:
	_reset()
	var state := Ledger.fresh()
	var host: int = hosts.keys()[0]
	for i: int in 10:
		orbit.on_hex_clean(tiles[i], true)
	assert_eq(_earned(), [], "ten cleans by crews he cannot see: no paint yet")
	assert_eq(int(GameState.flags.get("paint_search", 0)), 0)
	assert_eq(Ledger.host_cleaned(state, hosts, host, false), [] as Array[String])
	assert_eq(state["lying"], {Sampler.find_id(host): host})
	state = _reload(state)
	state = _reload(state)
	assert_eq(Ledger.host_cleaned(state, hosts, host, false), [] as Array[String], "reported again after a reload: still one find, still lying")
	assert_eq((state["lying"] as Dictionary).size(), 1)
	assert_eq(Ledger.lumi_at(state, tiles[40] if tiles[40] != host else tiles[41]), [] as Array[String])
	var got := Ledger.lumi_at(state, host)
	assert_eq(got, [Sampler.find_id(host)] as Array[String])
	assert_eq(Ledger.lumi_at(state, host), [] as Array[String], "taken once")
	assert_eq(Ledger.host_cleaned(state, hosts, host, true), [] as Array[String], "and a late report does not give it again")
