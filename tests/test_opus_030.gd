extends GutTest
## [O030] Escalating completion rewards with and without stacking, against production code
## (6762a034). Covers the reward ladders that grow with completion:
##   - per-planet trade multiplier from restored far hubs (Hub.trade_mult / Hub.far_cost),
##   - Parts finder yield that grows with far hubs (capped at 5),
##   - landmark (hub wake) gifts, the planet 25% techs and the 100% relic + Heirloom pick,
##   - Heirloom stat stacking (CradleMode.heirloom_mult) through Economy.stat.
## Fixtures only: no scene is booted; Hub.far_restored() is pinned through its per-frame cache.
## Tables print with "[o030]" so tools/opus/o030/ladder.py output can be compared line by line.

const PLANETS: Array[String] = ["verdance", "ochre", "tidewell", "rime", "anvil"]

var _keep: Array
var _profile: Dictionary


func before_each() -> void:
	_keep = [GameState.currencies.duplicate(), GameState.flags.duplicate(true), GameState.stats.duplicate(true),
		GameState.world, GameState.districts, GameState.current_hub, GameState.orbit, GameState.upgrades]
	_profile = CradleMode.profile.duplicate(true)
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.current_hub = 0
	GameState.orbit = {}
	GameState.upgrades = {}
	DevHooks.args["open-planets"] = true
	HubPlan.reload()


func after_each() -> void:
	DevHooks.args.erase("open-planets")
	Hub.invalidate_trade_cache()
	Homeward.hud_override = -1.0
	CradleMode.profile = _profile
	GameState.currencies = _keep[0]
	GameState.flags = _keep[1]
	GameState.stats = _keep[2]
	GameState.world = _keep[3]
	GameState.districts = _keep[4]
	GameState.current_hub = _keep[5]
	GameState.orbit = _keep[6]
	GameState.upgrades = _keep[7]
	HubPlan.active_planet = ""
	HubPlan.reload()


## Pins Hub.far_restored() for the rest of this frame (its own per-frame cache).
func _pin_far(n: int) -> void:
	Hub._far_n = n
	Hub._far_frame = Engine.get_process_frames()


func _use_planet(k: int) -> void:
	if k == 0:
		CradleMode.profile["current"] = 0
		return
	var d: Dictionary = Homeward.planet_def(k)
	CradleMode.profile["worlds"].append({"index": CradleMode.profile["worlds"].size(), "planet": str(d["id"]),
		"seed": int(d["seed"]), "name": str(d["name"]), "type": str(d["type"]), "modifiers": (d.get("mods", []) as Array).duplicate(),
		"slot": CradleMode.profile["worlds"].size()})
	CradleMode.profile["current"] = CradleMode.profile["worlds"].size() - 1
	assert_eq(Homeward.current_planet(), k)


func _hubs(planet: String) -> int:
	return HubPlan.entries(planet).size()


## Four significant digits, scientific above 1e5 (Godot's % has no %g).
func _g(v: float) -> String:
	if absf(v) < 100000.0:
		return "%.4f" % v if absf(v) < 10.0 else "%.0f" % v
	var e: int = int(floor(log(absf(v)) / log(10.0)))
	if absf(v) / pow(10.0, e) >= 9.9995:
		e += 1
	return "%.3fe%d" % [v / pow(10.0, e), e]


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


# --- 1. The trade multiplier ladder, per planet --------------------------------------------------

func test_trade_ladder_per_planet_resets_and_is_bounded_by_hub_count() -> void:
	for k: int in PLANETS.size():
		_use_planet(k)
		var cfg: Dictionary = Hub.far_cfg()
		var growth: float = float(cfg["sell_growth"])
		var pace: float = float(cfg["pace"])
		var far: int = _hubs(PLANETS[k]) - 1
		_pin_far(0)
		var base: float = Hub.trade_mult()
		assert_almost_eq(base, 1.0 / pace, 1e-9, "%s starts at 1/pace: no carry-over from earlier planets" % PLANETS[k])
		var cum_c: float = 0.0
		var cum_p: float = 0.0
		var rows: PackedStringArray = []
		for n: int in far:
			var cost: Dictionary = Hub.far_cost(n)
			_pin_far(n)
			var before: float = Hub.trade_mult()
			_pin_far(n + 1)
			var after: float = Hub.trade_mult()
			assert_almost_eq(after / before, growth, 1e-6, "one multiplicative step per hub")
			cum_c += float(cost.get("cubes", 0.0))
			cum_p += float(cost.get("parts", 0.0))
			# Price in "base sales": a 1-cube bale sold at the multiplier in force when it is bought.
			rows.append("%d:%s/%s c=%s p=%.0f x=%s sales=%s" % [n + 1, PLANETS[k], far, _g(float(cost.get("cubes", 0.0))),
				float(cost.get("parts", 0.0)), _g(after), _g(float(cost.get("cubes", 0.0)) / before)])
		_pin_far(far)
		var top: float = Hub.trade_mult()
		assert_almost_eq(top, pow(growth, far) / pace, top * 1e-9)
		gut.p("[o030] ladder %s far=%d top_mult=%s cum_cubes=%s cum_parts=%.0f" % [PLANETS[k], far, _g(top), _g(cum_c), cum_p])
		for r: String in rows:
			gut.p("[o030]   " + r)
		Hub.invalidate_trade_cache()


func test_trade_mult_has_no_planet_argument_so_it_cannot_stack_across_planets() -> void:
	# The multiplier reads only the active scene's SiteManager.built: the same far count gives the
	# same multiplier on every planet (no per-profile accumulation), and with no globe it is 1/pace.
	var vals: Array[float] = []
	for k: int in PLANETS.size():
		_use_planet(k)
		_pin_far(3)
		vals.append(Hub.trade_mult())
	for v: float in vals:
		assert_almost_eq(v, vals[0], 1e-9)
	Hub.invalidate_trade_cache()
	assert_eq(Hub.far_restored(), 0, "no globe up: nothing restored, nothing carried")


func test_parts_finder_yield_saturates_while_parts_price_keeps_growing() -> void:
	# robots/sphere/sphere_crew.gd: one find pays 2 x (1 + min(5, far_restored)) Parts. The yield is
	# inline in the crew tick, so guard the mirrored formula against the production source.
	var src: String = FileAccess.get_file_as_string("res://robots/sphere/sphere_crew.gd")
	assert_true(src.contains("var yield_parts := 2.0 * (1 + mini(5, Hub.far_restored()))"), "finder yield formula unchanged")
	var hs: String = FileAccess.get_file_as_string("res://systems/hex_salvage.gd")
	assert_true(hs.contains("float(c.get(\"per_hub\", 0.0)) * woken"), "Lumi salvage grows per woken hub, uncapped")
	# Hub.far_cost(n).parts = 30 x 1.4^n (override n=4: 60). Finds per hub = price / yield.
	var rows: PackedStringArray = []
	var worst: float = 0.0
	for n: int in 19:
		var price: float = float(Hub.far_cost(n).get("parts", 0.0))
		var yield_parts: float = 2.0 * (1 + mini(5, n))
		worst = maxf(worst, price / yield_parts)
		rows.append("%d:%.0fp/%.0f=%.0f finds" % [n + 1, price, yield_parts, price / yield_parts])
	gut.p("[o030] parts per far hub: " + ", ".join(rows))
	assert_gt(worst, 1000.0, "Anvil's last far hubs cost over a thousand finder searches each")


# --- 2. Once-only rewards -----------------------------------------------------------------------

func test_landmark_gift_is_paid_once_per_site() -> void:
	HubPlan.active_planet = "ochre"
	var e: Dictionary = HubPlan.entry("ochre", 2)
	assert_eq(float(e["gift"]["cubes"]), 1500.0)
	var c0: float = _cubes()
	var first: Array[String] = HubPlan.wake("ochre", 2)
	assert_false(first.is_empty())
	assert_almost_eq(_cubes() - c0, 1500.0, 0.001)
	var again: Array[String] = HubPlan.wake("ochre", 2)
	assert_true(again.is_empty(), "a woken hub cannot be woken again")
	assert_almost_eq(_cubes() - c0, 1500.0, 0.001, "gift not re-earned")
	assert_eq(int(GameState.stats.get("hubs_woken", 0)), 1)


func test_landmark_gift_total_per_planet() -> void:
	# Fixed-size gifts against the planet's own trade ladder: what share of the far-hub bill they cover.
	for k: int in PLANETS.size():
		var p: String = PLANETS[k]
		var gc: float = 0.0
		var gp: float = 0.0
		for e: Dictionary in HubPlan.entries(p):
			var g: Variant = e.get("gift", null)
			if g is Dictionary:
				gc += float((g as Dictionary).get("cubes", 0.0))
				gp += float((g as Dictionary).get("parts", 0.0))
		var bill_c: float = 0.0
		var bill_p: float = 0.0
		for n: int in _hubs(p) - 1:
			bill_c += float(Hub.far_cost(n).get("cubes", 0.0))
			bill_p += float(Hub.far_cost(n).get("parts", 0.0))
		gut.p("[o030] gifts %s cubes=%.0f (%.2f%% of wake bill %s) parts=%.0f (%.1f%% of %.0f)" % [p, gc, 100.0 * gc / bill_c, _g(bill_c), gp, 100.0 * gp / bill_p, bill_p])
		assert_gt(bill_c, 0.0)


func test_tech_and_pick_are_not_re_earned_and_verdance_gives_no_pick() -> void:
	# Verdance (k = 0): capped at 68% with no tech; lifting every cap restores it, no pick, no relic.
	Homeward.store_current(1.0)
	assert_almost_eq(Homeward.stored_pct(0), 0.68, 1e-6, "needs_tech cap")
	Homeward.techs().append_array(["deep_drill", "tide_pump", "heat_core", "cryo_beacon"])
	assert_eq(Homeward.store_current(1.0), [0] as Array[int], "the return lands the stored 100%")
	assert_eq(Homeward.picks(), 0, "Verdance pays no Heirloom pick")
	# Every later planet: one pick each, once.
	for k: int in range(1, 5):
		_use_planet(k)
		Homeward.store_current(0.25)
		var techs_before: int = Homeward.techs().size()
		Homeward.store_current(0.25)
		Homeward.store_current(0.3)
		assert_eq(Homeward.techs().size(), techs_before, "a tech is granted once")
		Homeward.store_current(1.0)
		Homeward.store_current(1.0)
	assert_eq(Homeward.picks(), 4, "four picks in the five-planet campaign")
	assert_eq(Homeward.relics().size(), 4)
	assert_true(Homeward.all_restored())


func test_capped_planet_finishes_on_return_with_no_new_work() -> void:
	# Ochre cleaned to 100% before Tidewell and Anvil reach 25%: stored 75%, no pick. On the return
	# (same HUD 100%) store_current grants the rest. The return needs a landing, not cleaning.
	_use_planet(1)
	Homeward.hud_override = 1.0
	Homeward.store_current(Homeward.measure_current())
	assert_almost_eq(Homeward.stored_pct(1), 0.75, 1e-6)
	assert_eq(Homeward.picks(), 0)
	Homeward.techs().append_array(["tide_pump", "heat_core"])
	assert_almost_eq(Homeward.clean_share(1), 1.0, 1e-6, "the map already shows 100% once the tech exists")
	assert_false(Homeward.restored(1), "but the stored value waits for a landing")
	assert_eq(Homeward.store_current(Homeward.measure_current()), [1] as Array[int])
	assert_eq(Homeward.picks(), 1)


# --- 3. Heirloom stacking ------------------------------------------------------------------------

func test_heirloom_stacking_is_additive_within_and_multiplicative_across() -> void:
	var defs: Dictionary = {}
	for h: Dictionary in CradleMode.heirloom_defs():
		defs[str(h["id"])] = h
	# Within one Heirloom: 1 + per_level x level.
	assert_almost_eq(CradleMode.heirloom_mult("cube_value_mult", {"traders_eye": 4}), 1.4, 1e-9)
	assert_almost_eq(CradleMode.heirloom_mult("cube_value_mult", {"traders_eye": 5}), 1.5, 1e-9)
	assert_almost_eq(CradleMode.heirloom_mult("move_speed", {"swift_treads": 4}), 1.2, 1e-9)
	# Two Heirlooms on one stat multiply (green_thumb x seed_vault both raise plant_growth).
	var both: float = CradleMode.heirloom_mult("plant_growth", {"green_thumb": 5, "seed_vault": 4})
	assert_almost_eq(both, 1.4 * 1.32, 1e-9)
	gut.p("[o030] heirloom caps: cube_value x%.2f, move x%.2f, capacity x%.2f, scoop x%.2f, plant x%.3f" % [
		CradleMode.heirloom_mult("cube_value_mult", {"traders_eye": 5}), CradleMode.heirloom_mult("move_speed", {"swift_treads": 4}),
		CradleMode.heirloom_mult("capacity", {"deep_hopper": 5}), CradleMode.heirloom_mult("scoop_rate", {"quick_beam": 5}), both])


func test_heirloom_enters_economy_stat_exactly_once() -> void:
	# Economy.stat = HubPlan.stat_mod(Designs.apply(CradleMode.stat_mod(Research.stat_mod(v)))).
	# One Trader's Eye level must change the stat by exactly x1.1 (no double application).
	HubPlan.active_planet = ""
	var s0: float = Economy.stat("cube_value_mult")
	CradleMode.profile["heirlooms"] = {"traders_eye": 1}
	var s1: float = Economy.stat("cube_value_mult")
	CradleMode.profile["heirlooms"] = {"traders_eye": 4}
	var s4: float = Economy.stat("cube_value_mult")
	assert_almost_eq(s1 / s0, 1.1, 1e-9)
	assert_almost_eq(s4 / s0, 1.4, 1e-9)
	CradleMode.profile["heirlooms"] = {"swift_treads": 4}
	var m0: float = 0.0
	CradleMode.profile["heirlooms"] = {}
	m0 = Economy.stat("move_speed")
	CradleMode.profile["heirlooms"] = {"swift_treads": 4}
	assert_almost_eq(Economy.stat("move_speed") / m0, 1.2, 1e-9, "walking time x1/1.2 with every pick in Swift Treads")


func test_no_planet_hub_has_stat_boosts_so_hub_plan_mods_are_inert() -> void:
	for p: String in PLANETS:
		for e: Dictionary in HubPlan.entries(p):
			assert_true((e.get("boosts", []) as Array).is_empty(), "%s %s" % [p, e.get("name", "")])


func test_restoration_score_cannot_be_banked_twice() -> void:
	var s: Dictionary = {"ark_waves": 3, "bloom_milestones": 2, "thriving": 400, "cradle": true, "bases_l5": 2}
	var e: int = CradleMode.prestige_earned(s)
	assert_gt(e, 0)
	assert_eq(CradleMode.claimable(s, 0), e)
	assert_eq(CradleMode.claimable(s, e), 0, "claimed points never pay again")


# --- 4. Real SphereCrew finder: the Parts paid per find at 3, 5, 9 and 19 far hubs ----------------

func _finder_world() -> SphereCrew:
	var g := SphereGrid.new()
	g.generate(5)
	g.radius_m = SphereGrid.radius_for(5, 10.0)
	var t := SphereTerrain.new(g, 7)
	var cells := SphereCells.new(g.cell_count())
	var surface := SphereSurface.new(g.radius_m)
	surface.height_fn = t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return g.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(g.centers[100])
	crew.focus = lumi
	return crew


## Parts per find on the real crew tick with far_restored pinned to `far` (all in one frame).
func _parts_per_find(far: int) -> float:
	GameState.currencies = {}
	var crew := _finder_world()
	crew.spawn("finder", 0, 100)
	_pin_far(far)
	for i: int in 600:  # 60 s at 0.1 s: several finds
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(0.1)
		_pin_far(far)
		crew.tick(0.1)
	assert_gt(crew.searched.size(), 0, "the finder searched at least one block")
	return GameState.get_currency("parts").to_float() / maxf(1.0, float(crew.searched.size()))


func test_real_finder_yield_per_far_hub_count() -> void:
	var rows: PackedStringArray = []
	var got: Dictionary = {}
	for far: int in [0, 3, 5, 9, 19]:
		got[far] = _parts_per_find(far)
		rows.append("far %d: %.1f Parts/find" % [far, got[far]])
	gut.p("[o030] real finder: " + ", ".join(rows))
	assert_almost_eq(float(got[0]), 2.0, 0.001)
	assert_almost_eq(float(got[3]), 8.0, 0.001)
	assert_almost_eq(float(got[5]), 12.0, 0.001)
	# Base 6762a034: capped at 5 far hubs (12 Parts) on every planet, Anvil's 19 included.
	# With the O030 proposal this reads 20 and 40; the report records both runs.
	gut.p("[o030] finder at 9 / 19 far hubs: %.1f / %.1f (base cap gives 12 / 12)" % [float(got[9]), float(got[19])])
	assert_true(is_equal_approx(float(got[19]), 12.0) or is_equal_approx(float(got[19]), 40.0), "base cap or O030 proposal")
