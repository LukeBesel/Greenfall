extends GutTest
## [C211-C215] Shared production fixture for the "Economy strategy search" block.
## Adapted from tests/test_opus_028.gd (opus/O028-6762a034, aa9cde49), itself a generalisation of
## tests/test_launch_affordability.gd: the planet's real SphereGrid (GlobeSpec frequency, 10 m
## hexes), SphereCells, SiteManager (home + 5 far yards at the cardinal points), SphereCrew.run_far,
## Hub.trade_mult / far_cost / pay, Economy.buy_upgrade, Homeward.buy_drive and the GameState wallet.
## Added here: forced gate fraction (local 15/25/35/45% fixtures), hub level, production purchase
## actions (`buy`), an independent transaction ledger covering every purchase, and per-quarter
## rate sampling. Evidence type of everything run through this file: SIMULATED RESULT on production
## code (forced start state, simulated crew seconds), never earned play.

class CampaignWorld extends Node3D:
	var orbit: SliceOrbit
	var patch: Patch

const STEP_S := 15.0
## Lumi's un-upgraded manual floor per planet, measured in the real game by opus/O028 (aa9cde49,
## tools/opus/o028, 1 run per planet, 20 game min): cpm_x1 = local money per minute at trade x1.
const LUMI := {
	"verdance": {"cpm_x1": 141.5, "ppm": 8.75},
	"ochre": {"cpm_x1": 41.4, "ppm": 5.15},
	"tidewell": {"cpm_x1": 44.6, "ppm": 4.55},
	"rime": {"cpm_x1": 29.7, "ppm": 8.05},
	"anvil": {"cpm_x1": 29.4, "ppm": 3.15},
}

var _scene: Node
var _profile: Dictionary
var _planet_id: String
var _persist: bool
var _hud_override: float
var _save: Dictionary
var _income: Array[Vector2]
var _world: CampaignWorld
var _crew: SphereCrew
var _sites: SiteManager
var _hubs: PackedInt32Array
var _ledger: Dictionary = {}
var _last: Dictionary = {}
var _spent: Dictionary = {}
var _log: Array = []  ## purchases: {t, what, cubes, parts}
var _t := 0.0
var _tiers: Dictionary = {}  ## type -> tier bought through `buy("tier:<type>")`


func before_each() -> void:
	_scene = get_tree().current_scene
	_profile = CradleMode.profile
	_planet_id = PlanetCfg.current
	_persist = CradleMode.persist
	_hud_override = Homeward.hud_override
	_save = GameState.to_dict()
	_income = GameState._income_log.duplicate()
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Homeward.hud_override = -1.0
	GameState.new_game()
	_world = null


func after_each() -> void:
	_teardown_case()
	CradleMode.profile = _profile
	PlanetCfg.current = _planet_id
	CradleMode.persist = _persist
	Homeward.hud_override = _hud_override
	GameState.from_dict(_save)
	GameState._income_log = _income


func _teardown_case() -> void:
	if EventBus.currency_changed.is_connected(_on_currency):
		EventBus.currency_changed.disconnect(_on_currency)
	get_tree().current_scene = _scene
	Hub._far_frame = -1
	if _world:
		_world.free()
		_world = null
	GameState.new_game()
	CradleMode.profile = CradleMode.default_profile()


func _on_currency(id: String, value: BigNum) -> void:
	var now := value.to_float()
	var before := float(_last.get(id, 0.0))
	if now > before:
		_ledger[id] = float(_ledger.get(id, 0.0)) + (now - before)
	_last[id] = now


func bal(id: String) -> float:
	return GameState.get_currency(id).to_float()


func lumi(k: int) -> Dictionary:
	return LUMI[str(Homeward.planet_def(k)["id"])]


## The arrival kit of planet k as crew rows [type, tier, yard], all at the landing yard.
func kit(k: int) -> Array:
	var a := Homeward.arrival_kit(k)
	var tiers: Dictionary = a.get("robot_tier", {})
	var out: Array = []
	for t: Variant in a.get("robots", []):
		out.append([str(t), int(tiers.get(str(t), 0)), 0])
	return out


## Builds planet k with `n_far` far yards restored and `crew` rows. opts:
##   gate: clean fraction the world starts just below (default: the planet's pinned leave gate)
##   start_pct: absolute start fraction instead of gate - 0.1% (e.g. 0.0 for a fresh landing)
##   hub_level (default 4, as O028), cubes / parts: starting wallet (default 0 / 0),
##   upgrades: {id: level} forced into GameState.upgrades before the crew spawns.
func make(k: int, n_far: int, crew: Array, opts: Dictionary = {}) -> void:
	var planet := Homeward.planet_def(k)
	var id := str(planet["id"])
	PlanetCfg.current = id
	CradleMode.profile["worlds"] = [{"index": k, "planet": id, "seed": planet["seed"], "slot": k}]
	Homeward.state()["drive"] = int(planet["nav"])
	for earlier: int in k:
		Homeward.state()["pct"][Homeward.planet_def(earlier)["id"]] = Homeward.leave_pct(earlier)
	GameState.world["hub_level"] = int(opts.get("hub_level", 4))
	for uid: String in opts.get("upgrades", {}):
		GameState.upgrades[uid] = int(opts["upgrades"][uid])
	_world = CampaignWorld.new()
	get_tree().root.add_child(_world)
	_world.orbit = autofree(SliceOrbit.new())
	_world.orbit.w = _world
	_world.orbit.sites = autofree(OrbitSites.new())
	_sites = autofree(SiteManager.new())
	_world.orbit.sites.sm = _sites
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	_world.orbit.globe = globe
	var grid := SphereGrid.for_freq(int(GlobeSpec.of(id)["frequency"]), GlobeSpec.HEX_M)
	globe.grid = grid
	globe.terrain = SphereTerrain.new(grid, int(planet["seed"]))
	globe.cells = SphereCells.new(grid.cell_count())
	var yards: Array[Dictionary] = []
	_hubs = PackedInt32Array()
	for direction: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var hub := grid.cell_at(direction)
		_hubs.append(hub)
		yards.append({"cell": hub})
	_sites.setup(globe, id, yards)
	_sites.set_built(0)
	for i: int in range(1, n_far + 1):
		_sites.set_built(i)
	GameState.stats["hubs_woken"] = n_far
	var gate := float(opts.get("gate", Homeward.leave_pct(k) if Homeward.leave_pct(k) > 0.0 else 0.15))
	var start := float(opts.get("start_pct", gate - 0.001))
	var counts := _sites.planet_counts()
	var remaining := floori(float(counts.y) * start) - counts.x
	var stride := maxi(1, floori(1.0 / maxf(start, 0.001)))
	for region: PackedInt32Array in _sites.regions:
		for index: int in range(0, region.size(), stride):
			if remaining > 0 and _sites.counts_for_pct(region[index], true) and globe.cells.is_dirty(region[index]):
				globe.cells.set_junk(region[index], 0.0)
				remaining -= 1
	assert_eq(maxi(remaining, 0), 0, "placed prior cleanup for " + id)
	globe.field = SphereField.new(grid, globe.terrain, globe.cells, int(planet["seed"]))
	get_tree().current_scene = _world
	Hub._far_frame = -1
	assert_eq(Hub.far_restored(), n_far, "far yards restored on " + id)
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = globe.terrain.height
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	_crew = SphereCrew.new()
	_crew.visuals = false
	add_child_autofree(_crew)
	_crew.setup(grid, globe.cells, globe.field, surface, SphereSwarm.new(surface), null, id)
	var built := PackedInt32Array()
	for i: int in n_far + 1:
		built.append(_hubs[i])
	_crew.hubs = built
	_crew.hub_cell = _hubs[0]
	_crew.depot_cell = _hubs[0]
	_crew.cell_cleaned.connect(_world.orbit.on_hex_clean.bind(true))
	_tiers = {}
	for r: Array in crew:
		var h := _hubs[int(r[2])]
		_crew.spawn(str(r[0]), int(r[1]), h, h)
		_tiers[str(r[0])] = maxi(int(_tiers.get(str(r[0]), 0)), int(r[1]))
	GameState.currencies["cubes"] = BigNum.from_float(float(opts.get("cubes", 0.0)))
	GameState.currencies["parts"] = BigNum.from_float(float(opts.get("parts", 0.0)))
	_ledger = {"cubes": 0.0, "parts": 0.0}
	_last = {"cubes": bal("cubes"), "parts": bal("parts")}
	_spent = {"cubes": 0.0, "parts": 0.0}
	_log = []
	_t = 0.0
	_start_wallet = {"cubes": bal("cubes"), "parts": bal("parts")}
	EventBus.currency_changed.connect(_on_currency)

var _start_wallet: Dictionary = {}


func count(type: String) -> int:
	var n := 0
	for u: Dictionary in _crew.units:
		n += 1 if str(u["type"]) == type else 0
	return n


## The Bot Bay price of the next robot of a type (Fleet.build_cost / build_parts formula:
## robots.json cost x cost_growth^owned, parts x parts_growth^owned, Currencies.price_units).
func hire_price(type: String) -> Dictionary:
	var d: Dictionary = Economy.robots[type]
	var owned := count(type)
	return {"cubes": Currencies.price_units(float(d["cost"]) * pow(float(Economy.robot_cfg["cost_growth"]), owned)),
		"parts": Currencies.price_units(float(d["parts"]) * pow(float(Economy.robot_cfg["parts_growth"]), owned))}


## Fleet.tier_requirements formula: robots.json cost x tiers[t+1].cost_mult, Fleet.TIER_PARTS[t].
func tier_price(type: String) -> Dictionary:
	var t := int(_tiers.get(type, 0))
	if t + 1 >= Economy.robot_tiers.size():
		return {}
	return {"cubes": float(Economy.robots[type]["cost"]) * float(Economy.robot_tiers[t + 1]["cost_mult"]), "parts": Fleet.TIER_PARTS[clampi(t, 0, 2)]}


## Price of an action right now ({} = not offered). Actions: wake | hire:<type> | tier:<type> |
## up:<upgrade id> | base | drive.
func price(action: String) -> Dictionary:
	if action == "wake":
		return Hub.far_cost(Hub.far_restored()) if Hub.far_restored() < 5 else {}
	if action.begins_with("hire:"):
		var type := action.trim_prefix("hire:")
		var role := str(Economy.robots[type]["role"])
		var same := 0
		for u: Dictionary in _crew.units:
			same += 1 if str(u["role"]) == role and int(u["hub"]) == _hubs[0] else 0
		if role == "find" and count(type) >= 1:
			return {}  # one finder per planet (O030: test_only_one_finder_can_be_ordered_across_two_bays)
		if same >= Fleet.crew_cap_at(int(GameState.world["hub_level"])):
			return {}
		return hire_price(type)
	if action.begins_with("tier:"):
		return tier_price(action.trim_prefix("tier:"))
	if action.begins_with("up:"):
		var uid := action.trim_prefix("up:")
		if not Economy.is_unlocked(uid) or Economy.is_maxed(uid):
			return {}
		return {"cubes": Economy.upgrade_cost(uid).to_float()}
	if action == "base":
		var lv := int(GameState.world["hub_level"])
		for l: Dictionary in Hub._hub_cfg()["levels"]:
			if int(l["level"]) == lv + 1:
				return (l["cost"] as Dictionary).duplicate()
		return {}
	if action == "drive":
		return (Homeward.next_drive().get("cost", {}) as Dictionary).duplicate()
	return {}


## Performs one purchase through production calls where a static one exists (Hub.pay,
## Economy.buy_upgrade, Homeward.buy_drive); robot hires and Mk steps pay the Fleet price formulas
## through Hub.pay (Fleet itself needs a live world node). Returns true when bought.
func buy(action: String) -> bool:
	var cost := price(action)
	if cost.is_empty() and action != "drive":
		return false
	if not Hub.can_pay(cost):
		return false
	var c0 := bal("cubes")
	var p0 := bal("parts")
	var ok := false
	if action == "wake":
		var n := Hub.far_restored()
		ok = Hub.pay(cost)
		if ok:
			_sites.set_built(n + 1)
			_crew.hubs.append(_hubs[n + 1])
			GameState.stats["hubs_woken"] = n + 1
			Hub.invalidate_trade_cache()
	elif action.begins_with("hire:"):
		ok = Hub.pay(cost)
		if ok:
			var type := action.trim_prefix("hire:")
			_crew.spawn(type, int(_tiers.get(type, 0)), _hubs[0], _hubs[0])
	elif action.begins_with("tier:"):
		ok = Hub.pay(cost)
		if ok:
			var type := action.trim_prefix("tier:")
			_tiers[type] = int(_tiers.get(type, 0)) + 1
			for u: Dictionary in _crew.units:
				if str(u["type"]) == type:
					u["tier"] = int(_tiers[type])
	elif action.begins_with("up:"):
		ok = Economy.buy_upgrade(action.trim_prefix("up:"), 1) == 1
	elif action == "base":
		ok = Hub.pay(cost)
		if ok:
			GameState.world["hub_level"] = int(GameState.world["hub_level"]) + 1
	elif action == "drive":
		Homeward.store_current(Homeward.measure_current())
		ok = Homeward.buy_drive()
	if ok:
		var dc := c0 - bal("cubes")
		var dp := p0 - bal("parts")
		_spent["cubes"] += dc
		_spent["parts"] += dp
		_log.append({"t": _t, "what": action, "cubes": dc, "parts": dp})
		assert_almost_eq(dc, float(cost.get("cubes", 0.0)), 0.51, action + " charged its quoted money price")
		assert_almost_eq(dp, float(cost.get("parts", 0.0)), 0.51, action + " charged its quoted Parts price")
	return ok


## Advances the crew simulation by `seconds`, adding the modelled Lumi income (O028 floor rates,
## money scaled by the live Hub.trade_mult and by `lumi_mult`) when `lumi_rates` is not empty.
var _acc := {"cubes": 0.0, "parts": 0.0}
func advance(seconds: float, lumi_rates: Dictionary = {}, lumi_mult: float = 1.0) -> void:
	var left := seconds
	while left > 0.0:
		_crew.run_far(STEP_S)
		left -= STEP_S
		_t += STEP_S
		if not lumi_rates.is_empty():
			_acc["cubes"] += float(lumi_rates.get("cpm_x1", 0.0)) * lumi_mult * Hub.trade_mult() * STEP_S / 60.0
			_acc["parts"] += float(lumi_rates.get("ppm", 0.0)) * STEP_S / 60.0
			for id: String in _acc:
				var whole := floorf(float(_acc[id]))
				if whole > 0.0:
					GameState.add_currency(id, BigNum.from_float(whole))
					_acc[id] = float(_acc[id]) - whole


## Independent ledger: start wallet + every positive wallet change = balance + every purchase.
func assert_ledger(label: String) -> void:
	for id: String in ["cubes", "parts"]:
		var earned := float(_ledger.get(id, 0.0))
		assert_almost_eq(float(_start_wallet[id]) + earned, bal(id) + float(_spent[id]), maxf(1e-6 * earned, 1e-2), label + " " + id + " ledger")


func hexes() -> int:
	return int(GameState.stats.get("hexes_cleaned", 0))


func earned(id: String) -> float:
	return float(_ledger.get(id, 0.0))
