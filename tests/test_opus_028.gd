extends GutTest
## O028 · Minimum recovery income after spending every currency on nonessential items at each
## launch gate.
##
## Fixture: the reduced-globe campaign harness of tests/test_launch_affordability.gd (real
## SphereGrid / SphereCells / SiteManager / SphereCrew.run_far / Hub.trade_mult / Homeward.buy_drive /
## GameState wallet), generalised so a case chooses the planet, how many far yards are restored,
## the crew (the arrival kit of data/homeward.json, or a minimal Verdance crew) and whether a
## Parts finder exists. Every case starts at the planet's real leave gate minus 0.1% with the
## local wallet AND the shared Parts at exactly 0 (the "spent everything on cosmetics" floor), then
## lets only renewable income run: crews (watched), optional modelled Lumi Parts, and an optional
## reinvest policy that wakes the next far yard (Hub.far_cost) as soon as it is affordable.
## An independent ledger sums every positive wallet change (EventBus.currency_changed) and must
## equal the balance plus everything the policy spent.
##
## Output: one "[o028]" line per case. Simulated seconds are real SphereCrew seconds; a case
## that hits the cap reports its measured rate and an extrapolation, labelled as such.

class CampaignWorld extends Node3D:
	var orbit: SliceOrbit
	var patch: Patch

const STEP_S := 15.0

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
var _spent_by_policy: Dictionary = {}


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
	if EventBus.currency_changed.is_connected(_on_currency):
		EventBus.currency_changed.disconnect(_on_currency)
	get_tree().current_scene = _scene
	Hub._far_frame = -1
	if _world:
		_world.free()
	CradleMode.profile = _profile
	PlanetCfg.current = _planet_id
	CradleMode.persist = _persist
	Homeward.hud_override = _hud_override
	GameState.from_dict(_save)
	GameState._income_log = _income


func _on_currency(id: String, value: BigNum) -> void:
	var now := value.to_float()
	var before := float(_last.get(id, 0.0))
	if now > before:
		_ledger[id] = float(_ledger.get(id, 0.0)) + (now - before)
	_last[id] = now


func _bal(id: String) -> float:
	return GameState.get_currency(id).to_float()


## Builds planet k at its leave gate minus 0.1%, `n_far` far yards restored (of the five main far
## yards), `crew` = [[type, tier, yard index], ...], optional finder at home. Wallet 0 / Parts 0.
var real_grid := true


func _make(k: int, n_far: int, crew: Array, finder: bool) -> void:
	var planet := Homeward.planet_def(k)
	var id := str(planet["id"])
	PlanetCfg.current = id
	CradleMode.profile["worlds"] = [{"index": k, "planet": id, "seed": planet["seed"], "slot": k}]
	Homeward.state()["drive"] = int(planet["nav"])
	for earlier: int in k:
		Homeward.state()["pct"][Homeward.planet_def(earlier)["id"]] = Homeward.leave_pct(earlier)
	GameState.world["hub_level"] = 4
	_world = CampaignWorld.new()
	get_tree().root.add_child(_world)
	_world.orbit = autofree(SliceOrbit.new())
	_world.orbit.w = _world
	_world.orbit.sites = autofree(OrbitSites.new())
	_sites = autofree(SiteManager.new())
	_world.orbit.sites.sm = _sites
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	_world.orbit.globe = globe
	# The planet's real grid (GlobeSpec frequency, 10 m hexes): crew regions (SphereWork.rings_for)
	# and haul distances at true scale. test_launch_affordability uses a 10,242-cell grid instead,
	# on which a kit crew runs out of region after about 63 hexes.
	var grid := SphereGrid.for_freq(int(GlobeSpec.of(id)["frequency"]), GlobeSpec.HEX_M) if real_grid else SphereGrid.for_hex_size(5, 10.0)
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
	var gate := Homeward.leave_pct(k) if Homeward.leave_pct(k) > 0.0 else 0.15
	var counts := _sites.planet_counts()
	var remaining := floori(float(counts.y) * (gate - 0.001)) - counts.x
	var stride := maxi(1, floori(1.0 / gate))
	for region: PackedInt32Array in _sites.regions:
		for index: int in range(0, region.size(), stride):
			if remaining > 0 and _sites.counts_for_pct(region[index], true) and globe.cells.is_dirty(region[index]):
				globe.cells.set_junk(region[index], 0.0)
				remaining -= 1
	assert_eq(remaining, 0, "placed prior cleanup for " + id)
	print("[o028] grid %s: %d cells, counted %d, crew rings %d" % [id, grid.cell_count(), counts.y, SphereWork.rings_for(grid, id)])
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
	if finder:
		_crew.spawn("finder", 1, _hubs[0], _hubs[0])
	for r: Array in crew:
		var h := _hubs[int(r[2])]
		_crew.spawn(str(r[0]), int(r[1]), h, h)
	# The floor: every unit of both currencies spent on nonessential items.
	GameState.currencies["cubes"] = BigNum.zero()
	GameState.currencies["parts"] = BigNum.zero()
	_ledger = {"cubes": 0.0, "parts": 0.0}
	_last = {"cubes": 0.0, "parts": 0.0}
	_spent_by_policy = {"cubes": 0.0, "parts": 0.0}
	EventBus.currency_changed.connect(_on_currency)


## The arrival kit of planet k as crew rows, all at the landing yard (data/homeward.json).
func _kit(k: int) -> Array:
	var kit := Homeward.arrival_kit(k)
	var tiers: Dictionary = kit.get("robot_tier", {})
	var out: Array = []
	for t: Variant in kit.get("robots", []):
		out.append([str(t), int(tiers.get(str(t), 0)), 0])
	return out


func _wake_next() -> bool:
	var n := Hub.far_restored()
	if n >= 5:
		return false
	var cost := Hub.far_cost(n)
	if not Hub.can_pay(cost):
		return false
	var c0 := _bal("cubes")
	var p0 := _bal("parts")
	assert_true(Hub.pay(cost))
	_spent_by_policy["cubes"] += c0 - _bal("cubes")
	_spent_by_policy["parts"] += p0 - _bal("parts")
	_sites.set_built(n + 1)
	_crew.hubs.append(_hubs[n + 1])
	GameState.stats["hubs_woken"] = n + 1
	Hub.invalidate_trade_cache()
	return true


## The finder robot at Fleet.build_cost / build_parts prices (robots.json base x growth^owned).
func _finder_price() -> Dictionary:
	var owned := 0
	for u: Dictionary in _crew.units:
		owned += 1 if str(u["type"]) == "finder" else 0
	var d: Dictionary = Economy.robots["finder"]
	return {"cubes": Currencies.price_units(float(d["cost"]) * pow(float(Economy.robot_cfg["cost_growth"]), owned)),
		"parts": Currencies.price_units(float(d["parts"]) * pow(float(Economy.robot_cfg["parts_growth"]), owned))}


func _buy_finder() -> bool:
	for u: Dictionary in _crew.units:
		if str(u["type"]) == "finder":
			return false
	var cost := _finder_price()
	if not Hub.can_pay(cost):
		return false
	var c0 := _bal("cubes")
	var p0 := _bal("parts")
	assert_true(Hub.pay(cost))
	_spent_by_policy["cubes"] += c0 - _bal("cubes")
	_spent_by_policy["parts"] += p0 - _bal("parts")
	_crew.spawn("finder", 1, _hubs[0], _hubs[0])
	return true


## Runs renewable income from the zero wallet until `target` is affordable or `cap_s` passes.
## lumi: modelled manual income {"cpm_x1": local money per minute at trade x1 (scaled by the live
## Hub.trade_mult, as Pace.dump_value and the scale are), "ppm": Parts per minute} taken from the
## real-game floor runs (tools/opus/o028); {} = crews only.
## policy: "none" | "wake" (wake the next far yard when affordable) | "wake+finder" (also buy one
## finder robot first, at Fleet prices). Returns a result dictionary and prints one line.
func _recover(label: String, target: Dictionary, cap_s: float, lumi: Dictionary, policy: String) -> Dictionary:
	var t := 0.0
	var wakes := 0
	var finder_t := -1.0
	var start_hex := int(GameState.stats.get("hexes_cleaned", 0))
	var first_cube_t := -1.0
	var acc := {"cubes": 0.0, "parts": 0.0}
	var wake_t: Array = []
	while t < cap_s and not Homeward.cost_ok(target):
		_crew.run_far(STEP_S)
		t += STEP_S
		if not lumi.is_empty():
			acc["cubes"] += float(lumi.get("cpm_x1", 0.0)) * Hub.trade_mult() * STEP_S / 60.0
			acc["parts"] += float(lumi.get("ppm", 0.0)) * STEP_S / 60.0
			for id: String in acc:
				var whole := floorf(float(acc[id]))
				if whole > 0.0:
					GameState.add_currency(id, BigNum.from_float(whole))
					acc[id] = float(acc[id]) - whole
		if first_cube_t < 0.0 and _bal("cubes") > 0.0:
			first_cube_t = t
		if policy == "wake+finder" and finder_t < 0.0 and _buy_finder():
			finder_t = t
		if policy.begins_with("wake"):
			while _wake_next():
				wakes += 1
				wake_t.append(int(t / 60.0))
	var earned_c := float(_ledger.get("cubes", 0.0))
	var earned_p := float(_ledger.get("parts", 0.0))
	# Independent ledger: every positive change = balance + what the policy spent.
	assert_almost_eq(earned_c, _bal("cubes") + float(_spent_by_policy["cubes"]), maxf(1e-6 * earned_c, 1e-3), label + " cubes ledger")
	assert_almost_eq(earned_p, _bal("parts") + float(_spent_by_policy["parts"]), 1e-3, label + " parts ledger")
	var reached := Homeward.cost_ok(target)
	var out := {"t": t, "reached": reached, "cubes": earned_c, "parts": earned_p, "wakes": wakes,
		"hexes": int(GameState.stats.get("hexes_cleaned", 0)) - start_hex, "trade": Hub.trade_mult(),
		"cubes_rate": earned_c / maxf(t, 1.0) * 60.0, "parts_rate": earned_p / maxf(t, 1.0) * 60.0,
		"first_cube_s": first_cube_t}
	var need_c := float(target.get("cubes", 0.0))
	var need_p := float(target.get("parts", 0.0))
	var eta := ""
	if not reached:
		# Extrapolate at the LAST trade level only from the closing 30 min would need a window;
		# keep it simple and conservative: the whole-run mean rate.
		var rc := earned_c / maxf(t, 1.0)
		var rp := earned_p / maxf(t, 1.0)
		var tc := 0.0 if need_c <= _bal("cubes") else (INF if rc <= 0.0 else (need_c - _bal("cubes")) / rc + t)
		var tp := 0.0 if need_p <= _bal("parts") else (INF if rp <= 0.0 else (need_p - _bal("parts")) / rp + t)
		out["eta_s"] = maxf(tc, tp)
		eta = " | NOT reached in cap; mean-rate extrapolation %s (money %s, Parts %s)" % [_h(maxf(tc, tp)), _h(tc), _h(tp)]
	print("[o028] %s | target %s | %.0f s (%.1f min) reached=%s | earned %.0f %s (%.0f/min), %.1f Parts (%.2f/min) | first income %.0f s | wakes %d at min %s, finder at %.0f s, trade now x%.3f, crew hexes %d%s" % [
		label, Homeward.cost_text(target), t, t / 60.0, str(reached), earned_c, Currencies.local_unit(),
		out.cubes_rate, earned_p, out.parts_rate, first_cube_t, wakes, str(wake_t), finder_t, Hub.trade_mult(), out.hexes, eta])
	return out


static func _h(s: float) -> String:
	if s == INF:
		return "never"
	return "%.1f h" % (s / 3600.0)


func _drive_cost(tier: int) -> Dictionary:
	for d: Dictionary in Homeward.cfg()["drive"]:
		if int(d["tier"]) == tier:
			return d["cost"]
	return {}


# --- Tests ------------------------------------------------------------------------------------

## The drive prices and arrival kits this report is about, read from production data.
func test_a_required_prices_and_kits() -> void:
	var mk5 := _drive_cost(5)
	var mk6 := _drive_cost(6)
	assert_eq(float(mk5.get("cubes", 0)), 1200000.0)
	assert_eq(float(mk5.get("parts", 0)), 300.0)
	assert_eq(float(mk6.get("cubes", 0)), 1200000.0)
	assert_eq(float(mk6.get("parts", 0)), 500.0)
	assert_true(_drive_cost(7).is_empty(), "Mk VII has no price")
	for k: int in range(1, 5):
		var kit := Homeward.arrival_kit(k)
		print("[o028] kit %s: %d %s, %d Parts, robots %s tiers %s" % [Homeward.planet_name(k), int(kit.get("cubes", 0)),
			Currencies.local_money(str(Homeward.planet_def(k)["id"])), int(kit.get("parts", 0)), str(kit.get("robots", [])), str(kit.get("robot_tier", {}))])
	# Tidewell's kit Parts equal Mk VI's Parts price exactly: a player who lands broke can just pay them.
	assert_eq(float(Homeward.arrival_kit(2).get("parts", 0)), float(mk6["parts"]))
	for n: int in 6:
		print("[o028] far wake %d costs %s; trade after it x%.3f" % [n + 1, str(Hub.far_cost(n)), pow(3.5, n + 1) / 3.2])


## Lumi's manual floor per planet, measured in the real game by tools/opus/o028/broke_lumi_run.gd
## (fresh globe, no gear, autoplay moving and selling, wallet swept to 0 on every credit, 20 game
## minutes at x8). cpm_x1 = local money per minute divided by the run's trade multiplier (x0.3125).
const LUMI := {
	"verdance": {"cpm_x1": 141.5, "ppm": 8.75},
	"ochre": {"cpm_x1": 41.4, "ppm": 5.15},
	"tidewell": {"cpm_x1": 44.6, "ppm": 4.55},
	"rime": {"cpm_x1": 29.7, "ppm": 8.05},
	"anvil": {"cpm_x1": 29.4, "ppm": 3.15},
}


func _lumi(k: int) -> Dictionary:
	return LUMI[str(Homeward.planet_def(k)["id"])]


## Verdance gate (Mk V): the repair route wakes every main yard, so 5 far yards are always restored.
func test_b_verdance_gate_mk5_standard_crew() -> void:
	var standard: Array = []
	for y: int in 6:
		standard.append_array([["scoopie", 1, y], ["scoopie", 1, y], ["haulbug", 1, y]])
	_make(0, 5, standard, true)
	var r := _recover("V gate, 18 Mk II + finder (test_launch_affordability crew)", _drive_cost(5), 4.0 * 3600.0, {}, "none")
	assert_true(r.reached, "the standard gate crew re-earns Mk V")


func test_c_verdance_gate_minimal_crew() -> void:
	var minimal := [["scoopie", 0, 0], ["haulbug", 0, 0]]
	_make(0, 5, minimal, false)
	var r := _recover("V gate, 1 Scoopie Mk I + 1 Haul Bug, crews only", _drive_cost(5), 2.0 * 3600.0, {}, "none")
	assert_gt(float(r.cubes), 0.0, "a minimal crew still earns cubes")
	assert_eq(float(r.parts), 0.0, "no crew Parts without a finder (product invariant)")
	_teardown_case()
	_make(0, 5, minimal, false)
	_recover("V gate, 1 Scoopie Mk I + 1 Haul Bug, + Lumi floor", _drive_cost(5), 6.0 * 3600.0, _lumi(0), "none")
	_teardown_case()
	_make(0, 5, minimal, false)
	_recover("V gate, 1 Scoopie Mk I + 1 Haul Bug, + Lumi floor, buys a finder", _drive_cost(5), 6.0 * 3600.0, _lumi(0), "wake+finder")


## Tidewell gate (Mk VI): no far-yard requirement, so 0..5 far yards are possible; kit crew only.
func test_e_tidewell_gate_kit_crew_by_far_yards() -> void:
	for n: int in [0, 1, 2, 3, 5]:
		_make(2, n, _kit(2), false)
		_recover("T gate, kit crew, %d far yards, crews only" % n, _drive_cost(6), 2.0 * 3600.0, {}, "none")
		_teardown_case()


func test_f_tidewell_gate_kit_crew_recovery_policies() -> void:
	for policy: String in ["none", "wake", "wake+finder"]:
		_make(2, 0, _kit(2), false)
		var r := _recover("T gate, kit crew, 0 far yards, + Lumi floor, policy %s" % policy, _drive_cost(6), 8.0 * 3600.0, _lumi(2), policy)
		if policy == "none":
			assert_false(r.reached, "without waking a yard Mk VI is out of reach for 8 h")
		else:
			assert_true(r.reached, "waking yards with Lumi's Parts recovers Mk VI from zero within 8 h")
		_teardown_case()
	_make(2, 0, _kit(2), false)
	var idle := _recover("T gate, kit crew, 0 far yards, crews only, policy wake", _drive_cost(6), 2.0 * 3600.0, {}, "wake")
	assert_eq(int(idle.wakes), 0, "crews alone never earn the Parts for a wake")


## Ochre and Rime gates need no purchase to launch; Anvil has none. Zero-wallet income with the
## kit crew and no far yard, and the time to the first far wake (the cheapest renewal purchase).
func test_g_no_purchase_gates_still_have_income() -> void:
	for k: int in [1, 3, 4]:
		var wake := Hub.far_cost(0)
		_make(k, 0, _kit(k), false)
		var r := _recover("%s gate, kit crew, 0 far yards, crews only, target first far wake" % Homeward.planet_name(k), wake, 1800.0, {}, "none")
		assert_gt(float(r.cubes), 0.0, "the kit crew earns local money from zero")
		assert_eq(float(r.parts), 0.0, "and no Parts")
		_teardown_case()
		_make(k, 0, _kit(k), false)
		_recover("%s gate, kit crew, 0 far yards, + Lumi floor, target first far wake" % Homeward.planet_name(k), wake, 3600.0, _lumi(k), "none")
		_teardown_case()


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


## Away pay: what the gate crews pay while Lumi is on another planet (RemoteProgress.compute,
## the production maths), per hour of play, against the 1.2M drive prices.
func test_h_away_pay_per_hour() -> void:
	var crews := {
		"Verdance gate 18 Mk II": [],
		"Verdance minimal": [{"type": "scoopie", "tier": 0}, {"type": "haulbug", "tier": 0}],
	}
	for y: int in 6:
		crews["Verdance gate 18 Mk II"].append_array([{"type": "scoopie", "tier": 1}, {"type": "scoopie", "tier": 1}, {"type": "haulbug", "tier": 1}])
	for k: int in range(1, 5):
		var list: Array = []
		for r: Array in _kit(k):
			list.append({"type": r[0], "tier": r[1]})
		crews["%s kit" % Homeward.planet_name(k)] = list
	for name: String in crews:
		var r := RemoteProgress.compute(crews[name], 3600.0)
		var per_h := float(r["cubes"]) + float(r["waiting_value"])
		print("[o028] away pay %s: %.0f per hour of play (%.1f h of play per 1.2M; cap %.0f h per stay)" % [name, per_h, 1200000.0 / maxf(per_h, 1e-9), RemoteProgress.CAP_S / 3600.0])
		assert_gt(per_h, 0.0)
